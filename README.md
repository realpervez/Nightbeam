# Nightbeam

An unofficial iPhone app for the Bajaj Pulsar N160. It finds a route with Apple Maps and sends the turns to the bike's own dashboard over Bluetooth, without the Bajaj app.

Nightbeam is not affiliated with or endorsed by Bajaj Auto or Apple.

> [!WARNING]
> This is a development build. Don't rely on it as your only navigation, and test new things while parked.

## The four tabs

| Tab | What is there |
| --- | --- |
| **Garage** | The bike's connection, where it is parked, alerts, and checks of the dashboard |
| **Maps** | Search, routes, stops and turn-by-turn directions |
| **Trips** | Recorded rides, and a fuel log that works out the mileage |
| **Documents** | Licence, insurance and other papers behind Face ID or the passcode, with reminders before they expire |

The [user guide](docs/user-guide.md) explains the features and says what hasn't been confirmed on a bike yet. The [setup guide](docs/setup.md) covers building it with Xcode.

## Names inside the code

The Xcode project, its folders and the saved data's folder are still called `ClusterNav`. Renaming them would change nothing in the app, and the last one would lose saved rides.

## Credits and licence

Nightbeam is built on [ClusterNav](https://github.com/Dakuaisu/ClusterNav) by Dakuaisu, whose routing, guidance and Bluetooth work make it possible; its [original README](docs/clusternav-readme.md) describes them. The look follows [n160tbt](https://github.com/hyderus/n160tbt) by hyderus. The other projects it learns from are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

It may be used, changed and shared for non-commercial purposes only: see the [licence](LICENSE.md).
