# TODOs

## Auth Index checks

Check indexes and delete behaviors on auth resources (session, tokens)

## Move `locale` from profile to user attributes resource

Right now a profile has attributes that are visible to only the user (respectively the `locale`), and other attributes that are also visible to friends. It would be easier if private stuff like the `locale` is in a separate user attributes resource (naming TBD), and then only the current user can view this resource, while friends can see the whole profile.
