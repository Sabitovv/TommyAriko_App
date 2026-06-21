"""OAuth token verification for Google and Apple Sign-In."""
import json
import jwt  # PyJWT
import requests as http_requests
from google.oauth2 import id_token as google_id_token
from google.auth.transport import requests as google_requests
from app.core.config import get_settings


class OAuthError(Exception):
    """Raised when OAuth token verification fails."""
    pass


def verify_google_id_token(token: str) -> dict:
    """Verify a Google ID token and return user info.
    
    Returns dict with keys: email, name, google_id
    """
    settings = get_settings()
    try:
        idinfo = google_id_token.verify_oauth2_token(
            token,
            google_requests.Request(),
            settings.google_client_id,
        )
        return {
            "email": idinfo["email"],
            "name": idinfo.get("name", ""),
            "google_id": idinfo["sub"],
        }
    except Exception as e:
        raise OAuthError(f"Invalid Google ID token: {e}")


def verify_google_access_token(token: str) -> dict:
    """Verify a Google OAuth access token and return user info.
    
    Uses Google's tokeninfo endpoint.
    Returns dict with keys: email, name, google_id
    """
    try:
        resp = http_requests.get(
            "https://www.googleapis.com/oauth2/v3/userinfo",
            headers={"Authorization": f"Bearer {token}"},
            timeout=10,
        )
        resp.raise_for_status()
        data = resp.json()
        if "email" not in data:
            raise OAuthError("Access token missing email scope")
        return {
            "email": data["email"],
            "name": data.get("name", ""),
            "google_id": data["sub"],
        }
    except http_requests.RequestException as e:
        raise OAuthError(f"Invalid Google access token: {e}")


# Apple's public keys endpoint
_APPLE_KEYS_URL = "https://appleid.apple.com/auth/keys"


def _fetch_apple_public_keys() -> list[dict]:
    """Fetch Apple's current public keys."""
    resp = http_requests.get(_APPLE_KEYS_URL, timeout=10)
    resp.raise_for_status()
    return resp.json()["keys"]


def verify_apple_identity_token(token: str) -> dict:
    """Verify an Apple identity token and return user info.
    
    Returns dict with keys: email, name, apple_id
    """
    try:
        # Decode header to get the key id
        header = jwt.get_unverified_header(token)
        kid = header["kid"]
        
        # Fetch Apple's public keys and find matching key
        apple_keys = _fetch_apple_public_keys()
        matching_key = None
        for key in apple_keys:
            if key["kid"] == kid:
                matching_key = key
                break
        
        if not matching_key:
            raise OAuthError("Apple key not found")
        
        # Build public key and verify token
        public_key = jwt.algorithms.RSAAlgorithm.from_jwk(json.dumps(matching_key))
        
        payload = jwt.decode(
            token,
            public_key,
            algorithms=["RS256"],
            audience=get_settings().apple_bundle_id or None,
            issuer="https://appleid.apple.com",
            options={"verify_aud": bool(get_settings().apple_bundle_id)},
        )
        
        return {
            "email": payload.get("email", ""),
            "name": "",  # Apple doesn't include name in the token
            "apple_id": payload["sub"],
        }
    except jwt.PyJWTError as e:
        raise OAuthError(f"Invalid Apple token: {e}")
    except Exception as e:
        raise OAuthError(f"Apple verification failed: {e}")
