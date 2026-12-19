#!/usr/bin/env python3
"""Apply repository-managed Miniflux user settings through the REST API."""

from __future__ import annotations

import json
import os
import sys
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


def read_config_file(variable: str) -> str:
    path = os.environ.get(variable)
    if not path:
        raise RuntimeError(f"Required setting {variable} is not configured")
    return Path(path).read_text(encoding="utf-8")


def api_request(base_url: str, token: str, method: str, endpoint: str, body=None):
    payload = None if body is None else json.dumps(body).encode("utf-8")
    headers = {"Accept": "application/json", "X-Auth-Token": token}
    if payload is not None:
        headers["Content-Type"] = "application/json"

    request = Request(
        base_url.rstrip("/") + endpoint,
        data=payload,
        headers=headers,
        method=method,
    )
    with urlopen(request, timeout=5) as response:
        raw = response.read()
        return json.loads(raw.decode("utf-8")) if raw else None


def wait_for_api(base_url: str, token: str, timeout: int = 60):
    deadline = time.monotonic() + timeout
    last_error = None

    while time.monotonic() < deadline:
        try:
            return api_request(base_url, token, "GET", "/v1/me")
        except HTTPError as error:
            if error.code not in (500, 502, 503, 504):
                raise RuntimeError(
                    f"Miniflux API request failed (HTTP {error.code})"
                ) from None
            last_error = f"HTTP {error.code}"
        except (URLError, TimeoutError, ConnectionError) as error:
            last_error = type(error).__name__
        time.sleep(2)

    detail = f" (last error: {last_error})" if last_error else ""
    raise RuntimeError(f"Miniflux API did not become ready within {timeout}s{detail}")


def main() -> int:
    credential_directory = os.environ.get("CREDENTIALS_DIRECTORY")
    if not credential_directory:
        raise RuntimeError("systemd credential directory is unavailable")

    token = (Path(credential_directory) / "api-key").read_text(
        encoding="utf-8"
    ).strip()
    if not token:
        raise RuntimeError("Miniflux configuration API key is empty")

    base_url = os.environ.get("MINIFLUX_API_URL", "http://127.0.0.1:3003")
    stylesheet = read_config_file("MINIFLUX_STYLESHEET_FILE")
    custom_js = read_config_file("MINIFLUX_CUSTOM_JS_FILE")

    user = wait_for_api(base_url, token)
    user_id = user.get("id") if isinstance(user, dict) else None
    if not isinstance(user_id, int):
        raise RuntimeError("Miniflux GET /v1/me did not return a valid user ID")

    try:
        api_request(
            base_url,
            token,
            "PUT",
            f"/v1/users/{user_id}",
            {
                "theme": "system_sans_serif",
                "stylesheet": stylesheet,
                "custom_js": custom_js,
            },
        )
    except HTTPError as error:
        raise RuntimeError(
            f"Miniflux settings update failed (HTTP {error.code})"
        ) from None

    print(f"Applied repository-managed settings to Miniflux user {user_id}.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:
        print(f"miniflux-configure: {error}", file=sys.stderr)
        sys.exit(1)
