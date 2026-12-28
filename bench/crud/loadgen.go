package main

import (
	"bufio"
	"bytes"
	"encoding/json"
	"flag"
	"fmt"
	"net"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	fineMaxUs   = 10000
	coarseMaxMs = 2000
	coarseBins  = 19900
	totalBins   = fineMaxUs + coarseBins + 1
)

type headerKV struct {
	key string
	val string
}

type headerSlice []headerKV

func (h *headerSlice) String() string {
	parts := make([]string, len(*h))
	for i, kv := range *h {
		parts[i] = kv.key + ": " + kv.val
	}
	return strings.Join(parts, ", ")
}

func (h *headerSlice) Set(raw string) error {
	if strings.ContainsAny(raw, "\r\n") {
		return fmt.Errorf("header contains newline: %q", raw)
	}
	key, val, ok := strings.Cut(raw, ":")
	if !ok {
		return fmt.Errorf("invalid header %q (expected Key: Value)", raw)
	}
	key = strings.TrimSpace(key)
	val = strings.TrimSpace(val)
	if key == "" {
		return fmt.Errorf("empty header name in %q", raw)
	}
	*h = append(*h, headerKV{key: key, val: val})
	return nil
}

type result struct {
	RPS      float64 `json:"rps"`
	P50Ms    float64 `json:"p50_ms"`
	P95Ms    float64 `json:"p95_ms"`
	P99Ms    float64 `json:"p99_ms"`
	Failed   uint64  `json:"failed"`
	Requests uint64  `json:"requests"`
}

func record(hist []uint64, d time.Duration) {
	us := d.Microseconds()
	if us < 0 {
		us = 0
	}
	if us < fineMaxUs {
		hist[us]++
		return
	}
	bin := fineMaxUs + int((us-fineMaxUs)/100)
	if bin >= totalBins-1 {
		hist[totalBins-1]++
		return
	}
	hist[bin]++
}

func binToMs(idx int) float64 {
	if idx < fineMaxUs {
		return float64(idx) / 1000.0
	}
	if idx >= totalBins-1 {
		return float64(coarseMaxMs)
	}
	return float64(fineMaxUs+(idx-fineMaxUs)*100) / 1000.0
}

func percentileMs(hist []uint64, total uint64, p float64) float64 {
	if total == 0 {
		return 0
	}
	target := uint64(float64(total)*p + 0.5)
	if target == 0 {
		target = 1
	}
	var acc uint64
	for i, n := range hist {
		acc += n
		if acc >= target {
			return binToMs(i)
		}
	}
	return binToMs(totalBins - 1)
}

func parseStatusCode(line []byte) (int, bool) {
	sp := bytes.IndexByte(line, ' ')
	if sp < 0 {
		return 0, false
	}
	rest := bytes.TrimLeft(line[sp+1:], " ")
	if len(rest) < 3 {
		return 0, false
	}
	if len(rest) > 3 && rest[3] != ' ' && rest[3] != '\r' && rest[3] != '\n' {
		return 0, false
	}
	code := 0
	for i := 0; i < 3; i++ {
		if rest[i] < '0' || rest[i] > '9' {
			return 0, false
		}
		code = code*10 + int(rest[i]-'0')
	}
	return code, true
}

func buildRequest(method, target, host string, headers headerSlice, body string) []byte {
	var hasHost, hasConn, hasContentLen bool
	for _, h := range headers {
		switch strings.ToLower(h.key) {
		case "host":
			hasHost = true
		case "connection":
			hasConn = true
		case "content-length":
			hasContentLen = true
		}
	}
	var buf bytes.Buffer
	buf.WriteString(method)
	buf.WriteByte(' ')
	buf.WriteString(target)
	buf.WriteString(" HTTP/1.1\r\n")
	if !hasHost {
		buf.WriteString("Host: ")
		buf.WriteString(host)
		buf.WriteString("\r\n")
	}
	if !hasConn {
		buf.WriteString("Connection: keep-alive\r\n")
	}
	if len(body) > 0 && !hasContentLen {
		buf.WriteString("Content-Length: ")
		buf.WriteString(strconv.Itoa(len(body)))
		buf.WriteString("\r\n")
	}
	for _, h := range headers {
		buf.WriteString(h.key)
		buf.WriteString(": ")
		buf.WriteString(h.val)
		buf.WriteString("\r\n")
	}
	buf.WriteString("\r\n")
	if len(body) > 0 {
		buf.WriteString(body)
	}
	return buf.Bytes()
}

func readResponse(br *bufio.Reader, expectStatus int) (statusOK bool, closeConn bool, err error) {
	line, err := br.ReadSlice('\n')
	if err != nil {
		return false, true, err
	}
	code, ok := parseStatusCode(line)
	statusOK = ok && code == expectStatus
	var contentLen int64
	for {
		h, err := br.ReadSlice('\n')
		if err != nil {
			return false, true, err
		}
		h = bytes.TrimSpace(h)
		if len(h) == 0 {
			break
		}
		lower := bytes.ToLower(h)
		if bytes.HasPrefix(lower, []byte("content-length:")) {
			val := bytes.TrimSpace(h[len("content-length:"):])
			n, perr := strconv.ParseInt(string(val), 10, 64)
			if perr != nil || n < 0 {
				return false, true, fmt.Errorf("bad content-length: %q", val)
			}
			contentLen = n
		} else if bytes.HasPrefix(lower, []byte("connection:")) && bytes.Contains(lower, []byte("close")) {
			closeConn = true
		} else if bytes.HasPrefix(lower, []byte("transfer-encoding:")) && bytes.Contains(lower, []byte("chunked")) {
			return false, true, fmt.Errorf("unsupported chunked transfer-encoding")
		}
	}
	if contentLen > 0 && code != 204 && code != 304 {
		if _, err := br.Discard(int(contentLen)); err != nil {
			return false, true, err
		}
	}
	return statusOK, closeConn, nil
}

func main() {
	rawURL := flag.String("url", "http://127.0.0.1:8000/health", "target URL")
	conc := flag.Int("c", 64, "concurrent connections")
	durSec := flag.Int("d", 10, "duration in seconds")
	method := flag.String("method", "GET", "HTTP method (GET, POST, PUT, DELETE, OPTIONS)")
	var headers headerSlice
	flag.Var(&headers, "header", "request header in 'Key: Value' format (repeatable)")
	body := flag.String("body", "", "request body string")
	expectStatus := flag.Int("expect-status", 200, "expected HTTP status code")
	outJSON := flag.Bool("json", false, "output single-line JSON (default)")
	outCSV := flag.Bool("csv-row", false, "output single CSV row: rps,p50_ms,p95_ms,p99_ms,fail")
	flag.Parse()

	if *outJSON && *outCSV {
		fmt.Fprintln(os.Stderr, "flags -json and -csv-row are mutually exclusive")
		os.Exit(1)
	}
	upperMethod := strings.ToUpper(strings.TrimSpace(*method))
	switch upperMethod {
	case "GET", "POST", "PUT", "DELETE", "OPTIONS":
	default:
		fmt.Fprintf(os.Stderr, "unsupported method: %q\n", *method)
		os.Exit(1)
	}
	if *expectStatus < 100 || *expectStatus > 599 {
		fmt.Fprintf(os.Stderr, "invalid -expect-status: %d\n", *expectStatus)
		os.Exit(1)
	}
	if *conc < 1 || *durSec < 1 {
		fmt.Fprintf(os.Stderr, "invalid -c (%d) or -d (%d)\n", *conc, *durSec)
		os.Exit(1)
	}

	u, err := url.Parse(*rawURL)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	host := u.Host
	target := u.RequestURI()
	reqBytes := buildRequest(upperMethod, target, host, headers, *body)

	dur := time.Duration(*durSec) * time.Second
	start := time.Now()
	deadline := start.Add(dur)

	hists := make([][]uint64, *conc)
	counts := make([]uint64, *conc)
	fails := make([]uint64, *conc)

	var wg sync.WaitGroup
	wg.Add(*conc)
	for i := 0; i < *conc; i++ {
		hists[i] = make([]uint64, totalBins)
		go func(idx int) {
			defer wg.Done()
			hist := hists[idx]
			var conn net.Conn
			var br *bufio.Reader
			defer func() {
				if conn != nil {
					_ = conn.Close()
				}
			}()
			for time.Now().Before(deadline) {
				if conn == nil {
					c, derr := net.DialTimeout("tcp", host, 2*time.Second)
					if derr != nil {
						fails[idx]++
						time.Sleep(time.Millisecond)
						continue
					}
					if tc, ok := c.(*net.TCPConn); ok {
						_ = tc.SetNoDelay(true)
					}
					conn = c
					br = bufio.NewReaderSize(c, 65536)
				}
				t0 := time.Now()
				if _, werr := conn.Write(reqBytes); werr != nil {
					_ = conn.Close()
					conn = nil
					if time.Now().Before(deadline) {
						fails[idx]++
					}
					continue
				}
				ok, closeConn, rerr := readResponse(br, *expectStatus)
				elapsed := time.Since(t0)
				if rerr != nil {
					_ = conn.Close()
					conn = nil
					if time.Now().Before(deadline) {
						fails[idx]++
					}
					continue
				}
				if closeConn {
					_ = conn.Close()
					conn = nil
				}
				if ok {
					counts[idx]++
					record(hist, elapsed)
				} else {
					fails[idx]++
				}
			}
		}(i)
	}
	wg.Wait()
	elapsed := time.Since(start).Seconds()

	merged := make([]uint64, totalBins)
	var totalReq, totalFail uint64
	for i := 0; i < *conc; i++ {
		totalReq += counts[i]
		totalFail += fails[i]
		for b, n := range hists[i] {
			merged[b] += n
		}
	}
	out := result{
		RPS:      float64(totalReq) / elapsed,
		P50Ms:    percentileMs(merged, totalReq, 0.50),
		P95Ms:    percentileMs(merged, totalReq, 0.95),
		P99Ms:    percentileMs(merged, totalReq, 0.99),
		Failed:   totalFail,
		Requests: totalReq,
	}
	if *outCSV {
		fmt.Printf("%.2f,%.3f,%.3f,%.3f,%d\n", out.RPS, out.P50Ms, out.P95Ms, out.P99Ms, out.Failed)
		return
	}
	_ = json.NewEncoder(os.Stdout).Encode(out)
}
