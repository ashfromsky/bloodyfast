import os
import threading

from fastapi import Depends, FastAPI, HTTPException, Response, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field

BEARER_TOKEN = "secret-token"
bearer_scheme = HTTPBearer(auto_error=False)


class Item(BaseModel):
    id: int
    name: str
    price: int
    in_stock: bool


class ItemInput(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    price: int = Field(gt=0)
    in_stock: bool = True


_lock = threading.Lock()
_items: list[Item] = [
    Item(id=1, name="Widget", price=1000, in_stock=True),
    Item(id=2, name="Gadget", price=2500, in_stock=False),
]
_next_id = 3


def require_bearer(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> str:
    if (
        credentials is None
        or credentials.scheme.lower() != "bearer"
        or credentials.credentials != BEARER_TOKEN
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Not authenticated",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return credentials.credentials


app = FastAPI(
    title="CRUD Benchmark API",
    version="1.0.0",
    description="FastAPI CRUD service for parity and performance benchmarking.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/items", response_model=list[Item])
def list_items() -> list[Item]:
    with _lock:
        return list(_items)


@app.get("/items/{item_id}", response_model=Item)
def get_item(item_id: int) -> Item:
    with _lock:
        for item in _items:
            if item.id == item_id:
                return item
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not Found")


@app.post(
    "/items",
    response_model=Item,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_bearer)],
)
def create_item(payload: ItemInput) -> Item:
    global _next_id
    with _lock:
        item = Item(
            id=_next_id,
            name=payload.name,
            price=payload.price,
            in_stock=payload.in_stock,
        )
        _next_id += 1
        _items.append(item)
        return item


@app.put(
    "/items/{item_id}",
    response_model=Item,
    dependencies=[Depends(require_bearer)],
)
def update_item(item_id: int, payload: ItemInput) -> Item:
    with _lock:
        for idx, item in enumerate(_items):
            if item.id == item_id:
                updated = Item(
                    id=item_id,
                    name=payload.name,
                    price=payload.price,
                    in_stock=payload.in_stock,
                )
                _items[idx] = updated
                return updated
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not Found")


@app.delete(
    "/items/{item_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    dependencies=[Depends(require_bearer)],
)
def delete_item(item_id: int) -> Response:
    with _lock:
        for idx, item in enumerate(_items):
            if item.id == item_id:
                del _items[idx]
                return Response(status_code=status.HTTP_204_NO_CONTENT)
    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Not Found")


if __name__ == "__main__":
    import uvicorn

    port = int(os.environ.get("PORT", "8000"))
    uvicorn.run(
        app,
        host="127.0.0.1",
        port=port,
        access_log=False,
        log_level="warning",
    )
