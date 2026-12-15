from __future__ import annotations

import os

os.environ.setdefault("ALLOW_INSECURE_AUTH_DEFAULTS", "1")

from fastapi.testclient import TestClient

from app.main import _compute_update_required, _version_less
from app.schemas import ClientUpdatePolicy


def test_version_less() -> None:
    assert _version_less("1.0.0", "1.0.1")
    assert not _version_less("1.0.1", "1.0.0")
    assert not _version_less("1.0.0", "")
    assert not _version_less("1.0.0", "0.0.0")


def test_compute_update_required_by_build() -> None:
    policy = ClientUpdatePolicy(
        minimum_version="0.0.0",
        latest_version="",
        minimum_build=0,
        latest_build=100,
        store_url="itms-beta://testflight.apple.com",
        message="update",
    )
    assert _compute_update_required(policy, client_version="1.0.0", client_build=50)
    assert not _compute_update_required(policy, client_version="1.0.0", client_build=100)


def test_client_update_endpoint_default_allows(client: TestClient) -> None:
    r = client.get("/client/update", params={"version": "1.0.0", "build": 1})
    assert r.status_code == 200
    body = r.json()
    assert body["update_required"] is False
    assert "store_url" in body
    assert body["client_build"] == 1


def test_admin_can_force_update(client: TestClient) -> None:
    login = client.post(
        "/auth/login",
        json={"email": "admin@example.com", "password": "AdminPass123!"},
    )
    assert login.status_code == 200
    token = login.json()["access_token"]
    put = client.put(
        "/admin/client-update",
        headers={"Authorization": f"Bearer {token}"},
        json={"latest_build": 200, "minimum_build": 150},
    )
    assert put.status_code == 200
    blocked = client.get("/client/update", params={"version": "1.0.0", "build": 100})
    assert blocked.status_code == 200
    assert blocked.json()["update_required"] is True
    ok = client.get("/client/update", params={"version": "1.0.0", "build": 200})
    assert ok.json()["update_required"] is False
