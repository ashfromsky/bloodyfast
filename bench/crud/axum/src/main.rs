use std::env;
use std::net::SocketAddr;
use std::sync::{Arc, Mutex};

use axum::extract::{FromRequestParts, Path, State};
use axum::http::header::{AUTHORIZATION, WWW_AUTHENTICATE};
use axum::http::request::Parts;
use axum::http::{HeaderValue, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::get;
use axum::{Json, Router};
use serde::{Deserialize, Serialize};
use serde_json::json;
use tower_http::cors::{Any, CorsLayer};
use utoipa::openapi::security::{HttpAuthScheme, HttpBuilder, SecurityScheme};
use utoipa::{Modify, OpenApi, ToSchema};
use utoipa_swagger_ui::SwaggerUi;

const BEARER_TOKEN: &str = "secret-token";

fn default_true() -> bool { true }

#[derive(Clone, Debug, Serialize, Deserialize, ToSchema)]
struct Item { id: u64, name: String, price: i64, in_stock: bool }

#[derive(Clone, Debug, Deserialize, ToSchema)]
struct ItemInput {
    name: String,
    price: i64,
    #[serde(default = "default_true")]
    in_stock: bool,
}

#[derive(Serialize, ToSchema)]
struct HealthResponse { status: &'static str }

struct ItemState { next_id: u64, items: Vec<Item> }

#[derive(Clone)]
struct AppState { store: Arc<Mutex<ItemState>> }

struct BearerAuth;

fn unauthorized_response() -> Response {
    let body = Json(json!({ "title": "Unauthorized", "status": 401, "detail": "Not authenticated" }));
    let mut res = (StatusCode::UNAUTHORIZED, body).into_response();
    res.headers_mut().insert(WWW_AUTHENTICATE, HeaderValue::from_static("Bearer"));
    res
}

fn not_found_response() -> Response {
    (StatusCode::NOT_FOUND, Json(json!({ "title": "Not Found", "status": 404, "detail": "Not Found" }))).into_response()
}

fn validate_input(input: &ItemInput) -> Option<Response> {
    let mut errors = Vec::new();
    let name_len = input.name.chars().count();
    if name_len < 1 {
        errors.push(json!({ "loc": ["body", "name"], "msg": "ensure this value has at least 1 characters", "type": "value_error.any_str.min_length" }));
    } else if name_len > 100 {
        errors.push(json!({ "loc": ["body", "name"], "msg": "ensure this value has at most 100 characters", "type": "value_error.any_str.max_length" }));
    }
    if input.price <= 0 {
        errors.push(json!({ "loc": ["body", "price"], "msg": "ensure this value is greater than 0", "type": "value_error.number.not_gt" }));
    }
    if errors.is_empty() { return None; }
    let detail = if errors.len() == 1 { "1 validation error".to_string() } else { format!("{} validation errors", errors.len()) };
    Some((StatusCode::UNPROCESSABLE_ENTITY, Json(json!({ "title": "Unprocessable Entity", "status": 422, "detail": detail, "errors": errors }))).into_response())
}

impl<S: Send + Sync> FromRequestParts<S> for BearerAuth {
    type Rejection = Response;

    async fn from_request_parts(parts: &mut Parts, _state: &S) -> Result<Self, Self::Rejection> {
        let Some(value) = parts.headers.get(AUTHORIZATION).and_then(|raw| raw.to_str().ok()) else {
            return Err(unauthorized_response());
        };
        let Some((scheme, rest)) = value.split_once(' ') else {
            return Err(unauthorized_response());
        };
        if !scheme.eq_ignore_ascii_case("bearer") || rest.trim() != BEARER_TOKEN {
            return Err(unauthorized_response());
        }
        Ok(BearerAuth)
    }
}

#[utoipa::path(get, path = "/health", responses((status = 200, description = "OK", body = HealthResponse)))]
async fn health() -> Json<HealthResponse> {
    Json(HealthResponse { status: "ok" })
}

#[utoipa::path(get, path = "/items", responses((status = 200, description = "List items", body = [Item])))]
async fn list_items(State(state): State<AppState>) -> Json<Vec<Item>> {
    Json(state.store.lock().expect("store mutex poisoned").items.clone())
}

#[utoipa::path(
    get, path = "/items/{id}",
    params(("id" = u64, Path, description = "Item ID")),
    responses((status = 200, description = "Item found", body = Item), (status = 404, description = "Not Found"))
)]
async fn get_item(State(state): State<AppState>, Path(id): Path<u64>) -> Response {
    let guard = state.store.lock().expect("store mutex poisoned");
    match guard.items.iter().find(|item| item.id == id) {
        Some(item) => (StatusCode::OK, Json(item.clone())).into_response(),
        None => not_found_response(),
    }
}

#[utoipa::path(
    post, path = "/items", request_body = ItemInput, security(("BearerAuth" = [])),
    responses((status = 201, description = "Item created", body = Item), (status = 401, description = "Unauthorized"), (status = 422, description = "Unprocessable Entity"))
)]
async fn create_item(_auth: BearerAuth, State(state): State<AppState>, Json(input): Json<ItemInput>) -> Response {
    if let Some(err) = validate_input(&input) { return err; }
    let mut guard = state.store.lock().expect("store mutex poisoned");
    let item = Item { id: guard.next_id, name: input.name, price: input.price, in_stock: input.in_stock };
    guard.next_id += 1;
    guard.items.push(item.clone());
    (StatusCode::CREATED, Json(item)).into_response()
}

#[utoipa::path(
    put, path = "/items/{id}",
    params(("id" = u64, Path, description = "Item ID")),
    request_body = ItemInput, security(("BearerAuth" = [])),
    responses((status = 200, description = "Item updated", body = Item), (status = 401, description = "Unauthorized"), (status = 404, description = "Not Found"), (status = 422, description = "Unprocessable Entity"))
)]
async fn update_item(_auth: BearerAuth, State(state): State<AppState>, Path(id): Path<u64>, Json(input): Json<ItemInput>) -> Response {
    if let Some(err) = validate_input(&input) { return err; }
    let mut guard = state.store.lock().expect("store mutex poisoned");
    let Some(slot) = guard.items.iter_mut().find(|item| item.id == id) else { return not_found_response(); };
    let updated = Item { id, name: input.name, price: input.price, in_stock: input.in_stock };
    *slot = updated.clone();
    (StatusCode::OK, Json(updated)).into_response()
}

#[utoipa::path(
    delete, path = "/items/{id}",
    params(("id" = u64, Path, description = "Item ID")),
    security(("BearerAuth" = [])),
    responses((status = 204, description = "Deleted"), (status = 401, description = "Unauthorized"), (status = 404, description = "Not Found"))
)]
async fn delete_item(_auth: BearerAuth, State(state): State<AppState>, Path(id): Path<u64>) -> Response {
    let mut guard = state.store.lock().expect("store mutex poisoned");
    let Some(idx) = guard.items.iter().position(|item| item.id == id) else { return not_found_response(); };
    guard.items.remove(idx);
    StatusCode::NO_CONTENT.into_response()
}

struct SecurityAddon;

impl Modify for SecurityAddon {
    fn modify(&self, openapi: &mut utoipa::openapi::OpenApi) {
        let components = openapi.components.get_or_insert_with(Default::default);
        components.add_security_scheme(
            "BearerAuth",
            SecurityScheme::Http(HttpBuilder::new().scheme(HttpAuthScheme::Bearer).bearer_format("JWT").build()),
        );
    }
}

#[derive(OpenApi)]
#[openapi(
    info(title = "CRUD Benchmark API", version = "1.0.0", description = "Axum CRUD service for parity and performance benchmarking."),
    paths(health, list_items, get_item, create_item, update_item, delete_item),
    components(schemas(Item, ItemInput, HealthResponse)),
    modifiers(&SecurityAddon)
)]
struct ApiDoc;

#[tokio::main]
async fn main() {
    let port: u16 = env::var("PORT").ok().and_then(|s| s.trim().parse::<u16>().ok()).filter(|&p| p >= 1).unwrap_or(8000);
    let state = AppState {
        store: Arc::new(Mutex::new(ItemState {
            next_id: 3,
            items: vec![
                Item { id: 1, name: "Widget".to_string(), price: 1000, in_stock: true },
                Item { id: 2, name: "Gadget".to_string(), price: 2500, in_stock: false },
            ],
        })),
    };
    let cors = CorsLayer::new().allow_origin(Any).allow_methods(Any).allow_headers(Any);
    let app = Router::new()
        .route("/health", get(health))
        .route("/items", get(list_items).post(create_item))
        .route("/items/{id}", get(get_item).put(update_item).delete(delete_item))
        .merge(SwaggerUi::new("/docs").url("/openapi.json", ApiDoc::openapi()))
        .layer(cors)
        .with_state(state);
    let addr = SocketAddr::from(([127, 0, 0, 1], port));
    let listener = tokio::net::TcpListener::bind(addr).await.expect("failed to bind TCP listener");
    println!("Listening on http://{addr}");
    axum::serve(listener, app).await.expect("server error");
}
