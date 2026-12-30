# Privacy policy: Sensors

Last updated: 30 December 2026

This policy covers the Android app **Sensors** (`com.github.jlmeunier.sensors`), published by Jean-Luc Meunier.

## Summary

The developer does not collect, receive, sell or share any personal data through this app. The app has no account, no advertising, no analytics and no tracking.

## Data stored on your phone

The app stores the following in its private storage:

- your settings: the sensor IDs you entered, the values to show, the refresh period and the widget's appearance;
- the last measurements read, and the time or error of the last reading.

The developer has no access to this data. If backup is turned on in your phone's settings, Android may include it in your own device backup or in a transfer to a new phone.

## Data sent over the internet

To show measurements, the app sends requests over HTTPS to the public sensor.community API (`data.sensor.community`). It does this at the refresh period you chose, when you tap the widget and when you save the settings.

Each request contains the ID of the sensor to read and the app's name. As with any internet connection, the server also receives your IP address. sensor.community is an independent project that handles these requests under its own terms: see [sensor.community](https://sensor.community).

The app sends no other data, and nothing to the developer.

## Permissions

The app uses internet and network-state access to read measurements, and standard background-work permissions to refresh the widget periodically, including after a restart. It does not request access to your location, contacts, files, camera or microphone.

## Deleting your data

Uninstall the app, or clear its storage in Android's settings, to delete the data it stores on your phone. Copies in an Android backup are managed in your Google account or phone settings.

## Children

The app is not directed at children and does not knowingly collect data from anyone.

## Changes

Any change to this policy will be published on this page with a new date.

## Contact

Questions about this policy: open an issue at <https://github.com/jlmeunier/Sensors/issues>.
