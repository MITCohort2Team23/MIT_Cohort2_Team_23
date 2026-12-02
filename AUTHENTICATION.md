# Authentication & Onboarding

This project did not contain an authentication backend, so the new flow ships with a
self-contained local implementation that can be replaced cleanly.

## Architecture

| Layer | File | Responsibility |
| --- | --- | --- |
| User model / validation | `APEXGP/Features/Authentication/Models/AppUser.swift` | `AppUser`, email and password rules |
| Service contract + local store | `APEXGP/Features/Authentication/Services/AuthenticationService.swift` | Sign in, sign up, session restore, onboarding, reset, sign out |
| Session / routing | `APEXGP/Features/Authentication/ViewModels/SessionStore.swift` | Authentication state, onboarding state, top-level route, legacy Home data sync |
| Sign-in form state | `APEXGP/Features/Authentication/ViewModels/AuthenticationViewModel.swift` | Field state, inline validation, duplicate-submit guard |
| Reset form state | `APEXGP/Features/Authentication/ViewModels/PasswordResetViewModel.swift` | Reset field state and validation |
| Screens | `APEXGP/Features/Authentication/Views/` and `APEXGP/Features/Onboarding/Views/DriverSelectionView.swift` | Login / Sign Up and Favourite Driver Selection |
| Launch routing | `APEXGP/App/AppRootView.swift` | Chooses authentication, onboarding, or the existing `RootTabView` |

## Local persistence

`LocalAuthenticationService` stores accounts in `UserDefaults` under
`apex.auth.accounts.v1` as JSON. Each record contains the user profile and a random
salt plus an iterated SHA-256 password digest. **Plaintext passwords are never
stored.** The signed-in user id is kept under `apex.auth.session.v1`.

Onboarding writes `favouriteDriverID` and `hasCompletedOnboarding` to the account
record. It also mirrors the first name to the existing `userName` key and the chosen
driver to `favouriteDriverIDs`, so the existing Home screen shows the new profile
without being redesigned.

This local store is for development/demo use only. It is not a substitute for a
server-side authentication system.

## Connecting a real backend

1. Add Firebase Auth (or Supabase Auth) to the target.
2. Create a new type, e.g. `FirebaseAuthenticationService: AuthenticationService`,
   and implement the same seven methods:
   - `restoreSession` → `Auth.auth().currentUser` plus the user profile document
   - `signIn` → `Auth.auth().signIn(withEmail:password:)`
   - `signUp` → `Auth.auth().createUser` + display name + profile document
   - `signIn(with:)` → Apple/Google credential exchange
   - `completeOnboarding` → update `favouriteDriverID` and `hasCompletedOnboarding`
     in Firestore/Supabase
   - `resetPassword` → `Auth.auth().sendPasswordReset(withEmail:)`
   - `signOut` → `Auth.auth().signOut()`
3. Pass it into the session at the app boundary:
   `SessionStore(service: FirebaseAuthenticationService())`.
4. No view or navigation code needs to change.

### Sign in with Apple

Add the **Sign in with Apple** capability to the target, then implement
`signIn(with: .apple)` using `ASAuthorizationAppleIDProvider` with a nonce and
exchange the identity token with Firebase/Supabase. The existing Apple button is
already wired to the service, which currently reports `socialNotConfigured` when
no provider is available.

### Google

Add the Google Sign-In SDK (or use `ASWebAuthenticationSession` with Supabase OAuth),
register the reversed client ID URL scheme, and implement
`signIn(with: .google)`. The existing Google button uses the same integration point.

### Password reset

The current `ForgotPasswordView` updates the local demo account directly. With a
real backend, send an expiring reset email instead of allowing an in-app password
change from an email address alone.

## Verification

On a machine with Xcode installed:

```sh
xcodebuild -project f1_team23.xcodeproj -scheme f1 \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build
```

The sandbox used to prepare this change did not have Xcode/Command Line Tools
installed, so compilation could not be executed here. All Swift files were
syntax-parsed with the tree-sitter Swift grammar, and the project uses a folder
reference for `APEXGP`, so new files are included automatically.
