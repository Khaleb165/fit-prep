# Android release signing

The application ID is `com.app.fitprep`. Use the existing upload key for this
app if it has already been distributed; an existing signing identity must not
be replaced without following the store's key rotation process.

Create `android/key.properties` locally with these entries:

```properties
storeFile=../upload-keystore.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=YOUR_KEY_ALIAS
keyPassword=YOUR_KEY_PASSWORD
```

`storeFile` is relative to `android/app` (or it can be an absolute path). The
example points to `android/upload-keystore.jks`. Use the actual path and
credentials for your upload key; never commit the properties file or keystore.
Store and provide them securely in CI as well.

As an alternative to placing passwords in the properties file, replace
`storePassword` and `keyPassword` with `storePasswordFile` and
`keyPasswordFile`, respectively. Each path is relative to `android/app` or
absolute and must point to a UTF-8 file containing the password on one line.
Keep those files private and backed up with the keystore.

Build with `flutter build appbundle --release` or
`flutter build apk --release`. Release builds fail if the configuration or
keystore is missing; debug builds do not require them.

Changing the application ID creates a separate Android app. It cannot update
the previous `com.example.fit_prep` installation or automatically access its
local data.
