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
	"sync"
	"time"
)

const (
	fineMaxUs   = 10000
	coarseMaxMs = 2000
	coarseBins  = 19900
	totalBins   = fineMaxUs + coarseBins + 1
)

type result struct {
	RPS      float64 `json:"rps"`
	P50Ms    float64 `json:"p50_ms"`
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

func readResponse(br *bufio.Reader) (statusOK bool, closeConn bool, err error) {
	line, err := br.ReadSlice('\n')
	if err != nil {
		return false, true, err
	}
	statusOK = bytes.Contains(line, []byte(" 200 ")) || bytes.HasSuffix(bytes.TrimSpace(line), []byte(" 200"))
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
		}
	}
	if contentLen > 0 {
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
	flag.Parse()

	u, err := url.Parse(*rawURL)
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	host := u.Host
	target := u.RequestURI()
	reqBytes := []byte("GET " + target + " HTTP/1.1\r\nHost: " + host + "\r\nConnection: keep-alive\r\n\r\n")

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
				ok, closeConn, rerr := readResponse(br)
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
		P99Ms:    percentileMs(merged, totalReq, 0.99),
		Failed:   totalFail,
		Requests: totalReq,
	}
	_ = json.NewEncoder(os.Stdout).Encode(out)
}
