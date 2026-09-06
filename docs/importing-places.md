# Importing Places

You can import Places in bulk by creating a Data Source. Read more in the [kiddo-place/data-sources](https://github.com/kiddo-place/data-sources) repo.

## Creating a new bulk import

1. Go to the Admin UI -> Places -> Data Source
2. Create a new one
3. Give it a name (private, just for us to know what is what) and paste a URL to the raw link to a geojson in the kiddo-place/data-sources repo.
4. Submit to create. It will automatically process it an create the places.
5. Places imported with a Data Source are initially not visible to users. To publish them, update the Data Source visibility to `default`.

## Re-syncing places from an existing Data Source

1. Update the corresponding geojson file in the kiddo-place/data-sources repo.
2. Locate the corresponding Data Source in the Admin UI -> Places -> Data Sources.
3. Click on the edit icon, then "Reprocess".

This will:

- Add places that didn't exist before
- Update attributes (like coordinates, name) of existing places
- Set the visibility of places that are not anymore in the geojson to `unlisted`.
