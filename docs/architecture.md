# Architecture

The kiddo.place API is an Elixir app that uses Phoenix and Ash with Postgres. It uses AshJsonAPI to provide a JSON API without having to create controller modules for each resource.

It's a JSON REST API, using AshJsonApi, and offers no public frontend. The only UI that exists is for internal backoffice concerns.

Background jobs use Oban.

## Data Model

Planned Data Model, might change in the future:

- Domain: Accounts
  - Resource: User
    - an authenticated user
  - Resource: UserIdentity
    - the connected auth identity for a user, e.g. Google, Apple, Sms
  - Resource: Profile
    - the user's profile. after first sign in, they don't have a profile and must create one in order to finish their onboarding
  - Resource: Verification
    - a verification attempt, currently only for SMS OTPs. used to exchange the OTP for a token pair in the OAuth Grant
  - Resource: Session
    - a user's session, which has a token chain or refresh tokens and access tokens. revoking a session revokes all tokens related to that session
  - Resource: RefreshToken
    - long-lived token to get a new token pair
  - Resource: AccessToken
    - short-lived token to make actual authenticated requests
  - Resource: ApiKey
    - currently unused, bootstrapped by ash_authentication

- Domain: Places
  - Resource: Place
    - a place, like a playground or other kid-friendly places. Users can select them to create an activity ("Check-in at a Place")

- Domain: Social
  - Resource: Friendship
    - friendship connection between two users
  - Resource: FriendCode
    - the code that can be used to add a user as their friend
  - Resource: FriendRequest
    - a user sending a request to another user to be friends
  - Resource: Activity
    - a post of a user saying "I'm at this place with my kids"
  - Resource: ActivityStatus
    - a status update to an activity, e.g. the activity ended

- Domain: Events
  - Resource: Event
    - event log, used as an outbox for notifications

- Domain: Notifications
  - Resource: PushRegistration
    - Push Notification Registration Token (for Apple Push Notification Services or Google Cloud Messaging) used to delivery notifications to a device
  - Resource: Notification
    - a notification (e.g. push notification) that should be delivered to a user
  - Resource: NotificationDelivery
    - the actual delivery (attempt) to deliver a notification to all user's push registration tokens

- Domain: App
  - Resource: RemoteConfig
    - a key-value store, used to change configuration or behavior of the app. For example Mapbox's API Token, so it can be rotated without an app update

### Future Feed/Timeline Stuff

In case we want to have the common timeline/feed concept, I planned some feed-related resources.

- Resource: Post
  - an envelope for an Activity, responsible to fanning out an activity to all user's feeds. Also allows us to have different post types in the future.
- Resource: FeedEntry
  - the activities (and maybe future other resources) listed in a specific user's feed, with Post as the envelope resource. Has the friendship as foreign-key, so the feed entries cascade delete when the friendship is deleted
  - `user_id` for the feed recipient
  - `post_id` for the related post
  - `friendship_id` for the friendship which caused the post to be added to the feed
