# MatchQuest — Project Architecture

## Overview
MatchQuest is a mobile-first dating app where profile information is progressively
unlocked through gameplay. Built with Flutter (mobile) + FastAPI (backend) +
PostgreSQL (database).

---

## Folder Structure

```
matchquest/
├── backend/
│   ├── app/
│   │   ├── main.py                        # FastAPI app entry point
│   │   ├── config.py                      # Environment config (Pydantic Settings)
│   │   ├── database.py                    # PostgreSQL async engine + session
│   │   ├── dependencies.py                # Shared FastAPI dependencies
│   │   │
│   │   ├── models/                        # SQLAlchemy ORM models
│   │   │   ├── __init__.py
│   │   │   ├── user.py
│   │   │   ├── photo.py
│   │   │   ├── like.py
│   │   │   ├── match.py
│   │   │   ├── game.py
│   │   │   ├── message.py
│   │   │   ├── notification.py
│   │   │   └── subscription.py
│   │   │
│   │   ├── schemas/                       # Pydantic request/response schemas
│   │   │   ├── __init__.py
│   │   │   ├── auth.py
│   │   │   ├── user.py
│   │   │   ├── match.py
│   │   │   ├── game.py
│   │   │   ├── message.py
│   │   │   └── notification.py
│   │   │
│   │   ├── routers/                       # API route handlers
│   │   │   ├── __init__.py
│   │   │   ├── auth.py                    # Register, login, refresh, Google OAuth
│   │   │   ├── users.py                   # Profile CRUD, photo upload
│   │   │   ├── discovery.py               # Swipe feed, filters
│   │   │   ├── likes.py                   # Like/pass actions
│   │   │   ├── matches.py                 # Match listing, unlock progress
│   │   │   ├── games.py                   # Game room + game sessions
│   │   │   ├── chat.py                    # REST chat history
│   │   │   ├── notifications.py           # Notification listing
│   │   │   └── admin.py                   # Admin dashboard endpoints
│   │   │
│   │   ├── services/                      # Business logic layer
│   │   │   ├── __init__.py
│   │   │   ├── auth_service.py            # JWT, password hashing, Google verify
│   │   │   ├── user_service.py            # Profile logic, photo management
│   │   │   ├── match_service.py           # Match creation, unlock logic
│   │   │   ├── game_service.py            # Game state machine
│   │   │   ├── chat_service.py            # Message persistence
│   │   │   ├── notification_service.py    # FCM push notifications
│   │   │   └── cloudinary_service.py      # Photo upload/delete
│   │   │
│   │   ├── websockets/                    # Real-time WebSocket handlers
│   │   │   ├── __init__.py
│   │   │   ├── manager.py                 # Connection manager
│   │   │   ├── chat_ws.py                 # Chat WebSocket endpoint
│   │   │   └── game_ws.py                 # Game state WebSocket endpoint
│   │   │
│   │   ├── middleware/                    # Custom middleware
│   │   │   ├── __init__.py
│   │   │   ├── rate_limiter.py            # Redis-backed rate limiting
│   │   │   └── logging_middleware.py      # Request/response logging
│   │   │
│   │   └── utils/                         # Shared utilities
│   │       ├── __init__.py
│   │       ├── security.py                # Password hash, JWT helpers
│   │       ├── validators.py              # Input sanitization
│   │       └── pagination.py             # Cursor-based pagination
│   │
│   ├── alembic/                           # DB migrations
│   │   ├── env.py
│   │   ├── script.py.mako
│   │   └── versions/
│   │       └── 0001_initial_schema.py
│   │
│   ├── tests/
│   │   ├── conftest.py
│   │   ├── test_auth.py
│   │   ├── test_matches.py
│   │   └── test_games.py
│   │
│   ├── alembic.ini
│   ├── requirements.txt
│   ├── Dockerfile
│   └── .env.example
│
├── frontend/
│   ├── lib/
│   │   ├── main.dart                      # App entry point
│   │   ├── app.dart                       # MaterialApp + routing
│   │   │
│   │   ├── core/
│   │   │   ├── theme/
│   │   │   │   ├── app_theme.dart         # Light + dark Material 3 themes
│   │   │   │   ├── colors.dart
│   │   │   │   └── typography.dart
│   │   │   ├── router/
│   │   │   │   └── app_router.dart        # GoRouter configuration
│   │   │   ├── network/
│   │   │   │   ├── api_client.dart        # Dio HTTP client + interceptors
│   │   │   │   └── websocket_client.dart
│   │   │   ├── storage/
│   │   │   │   └── secure_storage.dart    # Flutter Secure Storage wrapper
│   │   │   └── constants/
│   │   │       └── app_constants.dart
│   │   │
│   │   ├── features/
│   │   │   ├── auth/
│   │   │   │   ├── data/
│   │   │   │   ├── domain/
│   │   │   │   └── presentation/
│   │   │   │       ├── screens/
│   │   │   │       │   ├── splash_screen.dart
│   │   │   │       │   ├── onboarding_screen.dart
│   │   │   │       │   ├── login_screen.dart
│   │   │   │       │   └── register_screen.dart
│   │   │   │       └── widgets/
│   │   │   │
│   │   │   ├── discovery/
│   │   │   │   ├── data/
│   │   │   │   ├── domain/
│   │   │   │   └── presentation/
│   │   │   │       ├── screens/
│   │   │   │       │   └── discover_screen.dart
│   │   │   │       └── widgets/
│   │   │   │           ├── swipe_card.dart
│   │   │   │           └── swipe_stack.dart
│   │   │   │
│   │   │   ├── matches/
│   │   │   │   └── presentation/
│   │   │   │       └── screens/
│   │   │   │           ├── match_success_screen.dart
│   │   │   │           └── matches_screen.dart
│   │   │   │
│   │   │   ├── games/
│   │   │   │   └── presentation/
│   │   │   │       └── screens/
│   │   │   │           ├── game_room_screen.dart
│   │   │   │           └── unlock_progress_screen.dart
│   │   │   │
│   │   │   ├── chat/
│   │   │   │   └── presentation/
│   │   │   │       └── screens/
│   │   │   │           └── chat_screen.dart
│   │   │   │
│   │   │   ├── profile/
│   │   │   │   └── presentation/
│   │   │   │       └── screens/
│   │   │   │           └── profile_screen.dart
│   │   │   │
│   │   │   └── notifications/
│   │   │       └── presentation/
│   │   │           └── screens/
│   │   │               └── notifications_screen.dart
│   │   │
│   │   └── shared/
│   │       ├── widgets/
│   │       │   ├── app_button.dart
│   │       │   ├── app_text_field.dart
│   │       │   └── loading_indicator.dart
│   │       └── providers/
│   │           └── auth_provider.dart
│   │
│   ├── android/
│   ├── ios/
│   ├── pubspec.yaml
│   └── .env
│
├── database/
│   └── schema.sql                         # Full PostgreSQL schema
│
├── docker/
│   ├── docker-compose.yml                 # Full stack compose
│   ├── docker-compose.dev.yml             # Dev overrides
│   └── nginx/
│       └── nginx.conf                     # Reverse proxy config
│
└── docs/
    ├── API.md                             # API endpoint reference
    ├── SETUP.md                           # Local dev setup guide
    └── DEPLOYMENT.md                      # Railway deployment guide
```

---

## Key Architectural Decisions

### Backend
- **Async throughout**: `asyncpg` driver + `SQLAlchemy 2.0` async sessions
- **Repository pattern**: Services call DB via models, never raw SQL in routers
- **WebSockets**: Separate connection manager for chat and game state
- **JWT**: Short-lived access tokens (15min) + long-lived refresh tokens (30 days)

### Profile Unlock System
```
Match created → unlock_progress row inserted (level=0)
Game session completed → game_service increments XP
XP threshold crossed → level up → new fields revealed
Level 5 → chat_enabled = true
```

### Game State Machine
```
WAITING → ACTIVE → COMPLETED
Each game session tracks: current_question, scores, answers per user
WebSocket broadcasts state changes to both users in real-time
```

### Security Layers
1. JWT verification on every protected route
2. Rate limiting: 100 req/min per IP, stricter on auth endpoints
3. Cloudinary signed uploads (no direct public upload)
4. All user input validated via Pydantic before hitting the DB
5. Parameterized queries only (SQLAlchemy ORM, no raw string SQL)
