# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

SYT is a Flutter-based ride-hailing mobile application (similar to Uber) for passengers. The app connects passengers with drivers, handles real-time trip tracking via WebSockets, integrates with payment providers (Revolut/Stripe), and provides chat functionality during trips.

**Key Technologies:**
- Flutter 3.x / Dart ^3.5.3 (see pubspec.yaml for exact SDK constraints)
- Provider for state management
- Hive (hive_ce) for local storage
- Google Maps for mapping
- WebSockets (web_socket_channel) for real-time communication via WSS
- JWT authentication with automatic token refresh
- Flutter Secure Storage for sensitive data (tokens, user info)

## Development Commands

### Running the App
```bash
# Run on connected device/emulator
flutter run

# Run specific flavor (if configured)
flutter run --release

# Hot reload: press 'r' in terminal
# Hot restart: press 'R' in terminal
```

### Building
```bash
# Build APK (Android)
flutter build apk

# Build Android App Bundle (for production)
flutter build appbundle

# Build iOS (requires macOS)
flutter build ios
```

### Testing and Analysis
```bash
# Run all tests
flutter test

# Run specific test file
flutter test test/widget_test.dart

# Analyze code for issues
flutter analyze
```

### Code Generation
```bash
# Generate Hive adapters and other generated files
flutter pub run build_runner build

# Watch mode (auto-regenerate on changes)
flutter pub run build_runner watch

# Clean and rebuild
flutter pub run build_runner build --delete-conflicting-outputs
```

### Dependencies
```bash
# Get dependencies
flutter pub get

# Update dependencies
flutter pub upgrade

# Clean build artifacts
flutter clean
```

## Architecture

### Directory Structure

The app follows a feature-based architecture with shared utilities:

```
lib/
├── main.dart                    # App entry point, Provider setup
├── core/                        # Core shared functionality
│   ├── providers/              # Shared providers (location, etc.)
│   ├── services/               # Core services
│   └── webview/                # WebView utilities
├── feature/                    # Modern feature modules
│   ├── chat/                   # Real-time chat with driver
│   ├── pay_for_travel/         # Payment processing
│   ├── paymentStripe/          # Stripe integration
│   └── register/               # User registration
├── [feature-name]/             # Legacy feature modules (flat structure)
│   ├── Ui/                     # UI components
│   ├── data/
│   │   ├── models/            # Data models
│   │   ├── provider/          # Feature-specific providers
│   │   ├── repositories/      # Data repositories
│   │   └── service/           # API services
│   └── blocs/                 # BLoC pattern (if used)
├── universalServices/          # Global services (TokenService, etc.)
├── universalWidgets/           # Reusable widgets
├── utils/                      # Utilities (base_url.dart, etc.)
└── uappInitliaze/             # App initialization logic
```

**Note:** The codebase is transitioning from a flat feature structure to a nested `feature/` directory. Both patterns exist.

### Key Architectural Patterns

#### 1. State Management with Provider

The app uses `Provider` extensively. All providers are registered in `main.dart`:

- `AppInitializationProvider` - App startup sequence
- `RideProvider` - Trip request and routing logic
- `ChatProvider` & `PassengerChatOrchestrator` - Real-time chat
- `NotificationProvider` - Notification handling
- `PaymentProviderRevolut` - Revolut payment flow
- Location, animation, and feature-specific providers

**Important:** When adding new providers, register them in `main.dart` using `ChangeNotifierProvider` or `ChangeNotifierProxyProvider` if dependencies exist.

#### 2. Authentication Flow

Authentication is managed by `TokenService` (`lib/universalServices/token_service.dart`):

- JWT access/refresh tokens stored in Flutter Secure Storage
- Automatic token refresh when near expiry (2 min buffer)
- Uses a "lock" pattern (`_refreshFuture`) to prevent concurrent refresh attempts
- On 401/invalid refresh token, clears session and redirects to `/login`
- User info (name, email) also stored securely after login

**Key methods:**
- `TokenService.getStoredAccessToken()` - Read token without refresh
- `TokenService.getFreshAccessToken()` - Get valid token, refresh if needed
- `TokenService.saveTokens()` - Store access + refresh tokens
- `TokenService.clearTokens()` - Logout (clears all session data)

#### 3. WebSocket Architecture for Chat

The chat system uses a sophisticated pattern to handle multiple concurrent trip chats:

- `PassengerChatManager` (`feature/chat/data/provider/chat_manager.dart`) - Manages multiple WebSocket connections (one per trip)
  - Connects to `wss://empresas.syt.pt:443/ws/chat/{travelId}/`
  - Includes JWT token in query params and Authorization header
  - Auto-reconnects on disconnect with 5-second delay
  - Auto-closes connections 48 hours after trip start
- `PassengerChatOrchestrator` (`feature/chat/data/provider/chat_orchestrator.dart`) - Singleton that listens to all chat messages, handles notifications, and manages unread counts
  - Initialized with `PassengerUnreadMessagesProvider` and `notificationsBox`
  - Maintains cache of trip data (driver names, etc.) from history
- `PassengerUnreadMessagesProvider` - Tracks unread message counts per trip, syncs with Hive
- Messages stream through `PassengerChatManager.allMessagesStream`

**Important:**
- The orchestrator ignores messages from the user themselves and doesn't notify if the chat sheet is already open for that trip
- Always use `TokenService.getFreshAccessToken()` before opening WebSocket connections to ensure valid token

#### 4. Local Persistence with Hive

Hive boxes are initialized in `main.dart`:

- `notifications` - Stores `AppNotification` objects
- `lastProcessedMessageTimestamps` - Prevents duplicate message processing
- `user_data` - General user data and app state (e.g., `isAppInBackground`)

**Note:** Use `Hive.registerAdapter()` before opening boxes with custom types. Adapters are generated via `build_runner`.

#### 5. API Communication

- **Base URL:** Configured in `lib/utils/base_url.dart` (`https://empresas.syt.pt/api`)
- **HTTP Client:** Most services use `http` package or `Dio`
- **Authentication:** Services typically retrieve tokens via `TokenService` and add to headers
- **Structure:** Services are in `[feature]/data/service/` and return `Map<String, dynamic>` or models

Example pattern:
```dart
final token = await TokenService.getStoredAccessToken();
final response = await http.get(
  Uri.parse('${UrlGlobal.baseUrl}/endpoint'),
  headers: {'Authorization': 'Bearer $token'},
);
```

#### 6. Navigation

- Uses `MaterialApp` with named routes (defined in `main.dart`)
- Global `navigatorKey` allows navigation from services/providers
- Routes: `/login`, `/rideRequest`, `/paymentScreen`

#### 7. Location & Maps

- `google_maps_flutter` for map display
- `geolocator` + `permission_handler` for user location
- `geocoding` for address resolution
- TomTom API used for routing (API key in `.env`)
- Location providers handle permission requests and tracking

#### 8. Notifications

- `flutter_local_notifications` for push notifications
- `NotificationService` initialized in `main.dart`
- Notifications stored as `AppNotification` in Hive for persistence
- Different channels for trip updates, chat messages, etc.

#### 9. App Initialization Sequence

The app initialization is handled by `AppInitializationProvider` (`lib/uappInitliaze/app_initialize.dart`):

1. Loads environment variables from `assets/.env`
2. Requests notification permissions
3. Initializes location tracking via `LocationProvider`
4. Validates/refreshes authentication token if present
5. Sets `isInitialized` flag and displays main UI

**Note:** Until initialization completes, the app shows `EnterScreen`. The `AppLifecycleState` is tracked in Hive (`user_data.isAppInBackground`) to determine if app is in background.

## Environment Configuration

The app requires a `.env` file at `assets/.env`:

```
TOMTOM_API_KEY=your_key_here
# Add other API keys as needed
```

**Important:** Never commit `.env` to version control. It's listed in `.gitignore`.

## Key Dependencies

Major packages used in the project (see `pubspec.yaml` for versions):

**Core Flutter:**
- `provider` - State management
- `hive_ce` / `hive_ce_flutter` / `hive_ce_generator` - Local storage with adapters
- `flutter_secure_storage` - Secure credential storage

**Networking & Real-time:**
- `dio` - HTTP client
- `web_socket_channel` - WebSocket communication

**Maps & Location:**
- `google_maps_flutter` - Map display
- `geolocator` - Location tracking
- `geocoding` - Address resolution
- `permission_handler` - Runtime permissions

**UI & Utilities:**
- `flutter_dotenv` - Environment variable loading
- `flutter_local_notifications` - Local push notifications
- `flutter_inappwebview` - WebView for payment flows
- `uuid` - Unique ID generation
- `intl` - Internationalization
- `brasil_fields` - Brazilian-specific formatters

**Build Tools:**
- `build_runner` - Code generation runner

## Common Development Workflows

### Adding a New Feature Module

1. Create directory under `lib/feature/[feature-name]/`
2. Structure:
   ```
   [feature-name]/
   ├── Ui/              # Screens and widgets
   ├── data/
   │   ├── models/      # Data classes
   │   ├── provider/    # State management
   │   └── service/     # API calls
   ```
3. Register provider in `main.dart` if needed
4. Add routes if creating new screens

### Working with WebSockets

- Use `PassengerChatManager` to open/close connections per trip
- Subscribe to `allMessagesStream` for listening to all messages
- Message deduplication happens via `lastProcessedMessageTimestamps` box
- Always check if token is fresh before opening WebSocket: `await TokenService.getFreshAccessToken()`

### Handling Authentication Issues

If facing token/auth issues:

1. Check `TokenService` logs (search for `[TokenService]` in debug prints)
2. Verify refresh token endpoint returns both `access` and `refresh` tokens
3. Ensure `redirectToLogin()` is called on auth failures
4. Check if `navigatorKey` is properly attached to `MaterialApp`

### Running Code Generation

After modifying Hive models (annotated with `@HiveType` and `@HiveField`):

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

This regenerates `*.g.dart` files. Commit these generated files.

## Important Notes

- **API Base URL:** Production API is at `https://empresas.syt.pt/api`. Change in `lib/utils/base_url.dart` if needed.
- **Token Expiry:** Tokens auto-refresh 2 minutes before expiry. For long-lived connections (WebSockets), call `getFreshAccessToken()` before connecting.
- **Concurrent Trips:** The app supports multiple active trips with separate chat sessions.
- **Background State:** The app tracks whether it's in background via Hive (`user_data.isAppInBackground`).
- **Debug Prints:** Use `debugPrint()` with emoji prefixes for visibility (e.g., `✅`, `❌`, `🔵`).
- **Portuguese Comments:** Many comments and debug messages are in Portuguese.

## Android Signing

For production builds, signing keys are configured in:
- `android/key.properties` - Contains keystore path, passwords, and key alias
- `android/app/build.gradle` - References key.properties for release signing

**Important:** `key.properties` contains sensitive credentials and should never be committed to version control. Ensure this file exists with proper credentials before running production builds (`flutter build appbundle`).
