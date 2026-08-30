# TODOs

## Social Graph

Store the inviter's user id on the user

## Notifications

Add a notification resource and device tokens resource. A notification contains the text and has an oban job that delivers that notification to a user using FCM.

## App Config

Add a new app domain with a remote config resource. It has key-value pairs, for example for mapbox's API Token that is fetched in the App.

## AshAdmin in prod behind auth

Make AshAdmin accessible in prod behind proper authentication. And add authorization rules so only admins can do some operations.
