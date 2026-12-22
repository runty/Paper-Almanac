# Paper Almanac

*A daily East Asian–inspired paper almanac*

Paper Almanac is based on **Himekuri 日めくり**, Pluk’s original macOS tear-off calendar. It adapts Himekuri’s desktop pad and four of its print styles, Shōwa Print, Koyomi, Huangli, and Tong Sheng. Paper Almanac uses its own Metal paper physics engine to simulate how sheets lift, tear, and fall. [Original Himekuri source](https://github.com/pluk-inc/himekuri) · [Himekuri website](https://himekuri.app/)

Paper Almanac works offline on Mac, iPhone, and iPad and opens to the local date. The default Yut Lik theme shows the lunar date, solar term, a weekly proverb, and the day's Do and Avoid activities. In the app, tap or click an activity list to read it in full. Pick from fifteen themes, including Twin Pillars, Celestial Almanac, Fuji, Tsukikage, Tsukigoyomi, Rekichū, Kin’un, Illyeok, and Lịch Việt. Widgets follow the app’s theme by default.

![Twelve Mac themes, including Twin Pillars with its vertical year and day columns](docs/mac-themes.jpg)

## Finding a date by activity

On Mac, choose **Find a Date…** from the menu-bar calendar in any theme. On iPhone and iPad, tap the magnifying glass at the top of any page with **Do** and **Avoid** lists. Yut Lik, Twin Pillars, and Editorial Day always show these lists. If Shōwa Print, Koyomi, Huangli, or Tong Sheng shows the month grid, switch to the activity lists first. On an open iPhone Duo, choose **Find a date** in the sidebar.

Browse the activities or search in English or Chinese. Try “wedding” for **Get married** or “proposal” for **Get engaged**. Results start with the month on the pad and cover up to twelve months. Choose a different starting month or year to look further ahead or back. Each month separates **Do** and **Avoid** dates. Expand **No guidance** to see dates without a recommendation for that activity. Select a day to open its page. The search also includes activities omitted from the shorter lists printed on the page.

## Converting a Chinese lunar date

In any theme, choose **Convert Lunar Date…** from the paintbrush menu on iPhone or iPad, or the menu-bar calendar on Mac. Pick the Chinese lunar year, month, and day. Leap months are listed separately. **Show on calendar** opens the corresponding Gregorian date. Conversion works offline and follows the almanac’s Hong Kong time (UTC+8) for Gregorian dates from 1901 through 2100.

For example, the first day of the regular eleventh month of 2033 falls on November 22. Select the leap eleventh month instead and the first day falls on December 22.

## Tearing a page

Use a mouse or trackpad on Mac, or your finger on iPhone and iPad. Start on the paper below the binding.

- **Peek at the next day.** Drag either bottom corner straight up. Let go and the page settles back without changing the date.
- **Tear off a page.** Pull a bottom corner diagonally across the sheet or tug down on the date. Release the detached sheet to advance one day.
- **Finish a partial tear.** Let go partway through a tear. The loose sheet hangs from the part still attached to the binding. On iPhone and iPad, the pad stays put even when the loose paper swings partly offscreen. You can pick up either side, including any visible corner hanging over the edge of the pad.

The tear stays in place when you browse dates, change themes, or reopen the app on the same day. You get a fresh sheet when you finish tearing the page off or the calendar changes dates automatically. With **Auto Change Date** off, the tear stays in place overnight.

The sheet curls in 3D and casts a soft shadow as it lifts. You can hear the paper separate along the binding and feel it on devices that support haptics. With **Reduce Motion** enabled, the same gestures work without the animation.

## Moving the calendar and changing dates

On iPhone and iPad, tap the date number to return to today, or choose **Today** in the **Go to Date…** calendar. On Mac, drag the binding strip to move the calendar, including up to the menu bar and screen edges. Switching themes keeps the visible top-left corner in place. If the pad is against a screen edge, it stays there when you resize it or reopen the app. With Kin’un or Tsukigoyomi, you can also grab the exposed backing board above, beside, or below the paper. The pad follows you between regular desktops. When another app goes full screen on the pad’s display, the pad hides and returns when you leave full screen. Clicking the menu-bar calendar brings the pad forward on a regular desktop. Use that menu to jump to a date, change themes, or resize the pad.

Turn off **Auto Change Date** in the menu-bar calendar on Mac or the paintbrush menu on iPhone and iPad to keep the pad on its current page. It stays there across midnight and app relaunches. A tear advances the held page by one day. On iPhone and iPad, the large-text reading view has a **Tear to next day** button. Choose **Today** to hold the current date, or turn automatic updates back on to resume daily rollover.

## iPhone Duo

In landscape, opening the Duo fully or partway keeps the calendar on the right at the size and position recorded from the closed outer display. The app remembers this placement across relaunches. A scrollable menu on the left gives direct access to dates, settings, About, and all themes. Its compact type follows the selected theme, with gray checkboxes for settings and one divider below About.

When the Duo is closed, the paintbrush button sits on the right beneath the Wi-Fi indicator. On iPhone and iPad, the theme menu uses the filled pointed paintbrush symbol (`paintbrush.pointed.fill`).

## Widgets

To give one widget its own theme, touch and hold it on iPhone or iPad, or Control-click it on Mac. Choose **Edit Widget**, open **Theme**, and select a theme by name. Choose **Follow App Theme** to make that widget track the app again. A widget with a named theme keeps that theme when you change the app’s theme.

Tap or click **Do** or **Avoid** on a widget to open the calendar page for the date it shows. From that page, select either activity list to read it in full.

The **Extra Large Portrait** widget displays one complete, borderless page in your selected theme. On iPhone, open the widget picker from the Home Screen. On iPad, swipe right from the first Home Screen page to open Today View, then open the picker there. Choose **Paper Almanac** and swipe to the tall preview.

On iPhone, add **Daily Almanac** from the StandBy widget gallery. It uses the small widget’s compact date and theme reading, and iOS applies its red tint in Night Mode. [Set up StandBy on iPhone](https://support.apple.com/guide/iphone/use-standby-iph878d77632/ios)

## Twin Pillars

Twin Pillars prints the traditional Chinese year and day names in two vertical columns. Between them sit the large date numeral, the English weekday in vermilion, and the lunar date. A fine horizontal line introduces the activity lists, where 宜 (Do) and 忌 (Avoid) pick up the weekday’s red ink.

If you previously selected Desk Ledger or Almanac Columns, the app and widgets set to **Follow App Theme** automatically use Twin Pillars.

## Illyeok · 일력

Illyeok draws on a Korean wall calendar with a mint-green binding, a miniature month grid, and patterned date numerals. The page gives the lunar date using the Korean Dangi calendar in Seoul time and the day’s sexagenary name. Saturdays print in blue, and Sundays and January 1 print in red. A striped taegeuk sits behind the New Year’s Day numeral.

In the space the original pad set aside for handwritten notes, Illyeok prints a Korean proverb and an English reading. The 31 sayings rotate by civil date, including across New Year. The apps and widgets share the same offline collection. [Proverb credits](THIRD_PARTY_NOTICES.md)

## Lịch Việt

Lịch Việt pairs a red-and-gold blossom binding with green ruled daily pages inspired by Vietnamese tear-off calendars. The large Gregorian date sits above the Vietnamese lunar date, Can Chi day and year, and six traditional auspicious hours. A one-ink portrait beside the lunar day shows the animal of the day’s earthly branch. Sundays and lunar festivals print in red. On February 17, 2026, the page marks Tết Nguyên Đán and the start of Bính Ngọ, the Year of the Horse.

Lunar dates are calculated offline for 1901–2100 using the modern Vietnamese UTC+7 convention throughout. The calendar marks leap months and uses the Vietnamese zodiac, including the cat and water buffalo. [Vietnamese calendar rules](https://www.xemamlich.uhm.vn/calrules_en.html)

## Kin’un

Kin’un (金運) pairs butter-yellow sheets with a saffron backing board. A single gilt octagonal mirror sits above the binding. The colors draw on the custom of hanging yellow on a west wall as a wish for prosperity. Choose **Kin’un** from the Mac menu bar or the paintbrush menu on iPhone and iPad. [Print reference](https://www.nkcalendar.co.jp/products/calendar-naire/daily-calendar-naire/nk-553.html)

The full page shows the Japanese weekday, old-calendar date, Rokuyō, daily mansion, lunar age, tide name, and a Japanese saying with its English reading. The blue square shows the Moon’s phase at noon in Japan. On 一粒万倍日 (“one grain, ten thousandfold”) days, vermilion gourds and rice sprigs flank the inscription. The app calculates these days offline from the Japanese solar month and the day’s zodiac branch. To see the ornaments, open **Go to Date…** and choose April 15, 2027. [Calendar rule](https://www.ndl.go.jp/koyomi/chapter3/s6.html)

![Kin’un on March 3 and April 15, 2027. Gourds and rice sprigs frame the 一粒万倍日 inscription on the April page.](docs/kinun-pages.png)

## Rekichū

Rekichū (暦注) takes its name from the traditional annotations printed beside a date. The design draws on Shin Nippon Calendar’s small daily tear-off pad. Ordinary weekdays print in black, Saturdays in blue, and Sundays and Japanese public holidays in vermilion. The faint numeral beneath the date belongs to the next sheet.

![Rekichū in 2027. Friday, February 19 is black, Saturday, February 20 is blue, and the spring equinox holiday on March 21 is vermilion.](docs/nihon-pages.png)

Choose **Rekichū** in the Mac menu bar or the paintbrush menu on iPhone and iPad. The full page pairs a Japanese saying and its English reading with the Japanese old-calendar date, Rokuyō (六曜), the day’s mansion in the 28-day cycle (二十八宿), and lunar age at noon in Japan. Small widgets and CarPlay show a shorter reading with the date, Rokuyō, tide name, and Japanese saying.

The 140 sayings rotate once per day, continuing across New Year. The collection includes the 16 original Himekuri sayings and 124 additional selections. [Sources and credits](THIRD_PARTY_NOTICES.md)

The tide name follows the traditional old-calendar day classification. Actual coastal tide heights and times depend on the location. [Japanese calendar mansions](https://eco.mtk.nao.ac.jp/koyomi/wiki/C6F3BDBDC8ACBDC9.html) · [Japan Coast Guard tide guide](https://www.kaiho.mlit.go.jp/07kanku/senzaki/03_oyakudachi/pdf/guidebook2026.pdf)

## Tsukikage

Tsukikage (月影) means “moonlight.” Choose **Tsukikage** from the Mac menu-bar calendar or the paintbrush menu on iPhone and iPad. The blue-gray lunar print shows the phase and illuminated fraction for the displayed date, calculated at noon UTC. Near new moon, a constellation chart appears on the dim disk. On selected spaceflight anniversaries, a spacecraft drawing and a historical note mark the event.

![Three Tsukikage pages for 2027. January 18 shows a waxing gibbous Moon, January 7 traces Orion across the new moon, and July 20 marks the Apollo 11 landing.](docs/moon-pages.png)

The default sky notes use a northern mid-latitude viewpoint and require no location permission. To see where to look from your area, select **Use Current Location** in the same menu. Local notes give a guide star’s direction and approximate height above the horizon at 9 PM in your device’s time zone. The app rounds your coordinates to the nearest degree and shares them with its widgets on that device. Turning off **Use Current Location** clears the saved coordinates and restores the northern sky notes. If you revoke access in system settings, the app clears the saved coordinates when you reopen or return to it, even if only a widget uses Tsukikage.

## Tsukigoyomi

Tsukigoyomi (月暦) places an ivory tear-off sheet on an indigo board with a silver clip and a row of gold moon phases. The large ink disk follows the Moon at noon in Japan. Its flanking columns carry the current solar term and old-calendar date. Beneath it, the page gives the lunar age, traditional tide name, and the current microseason in Japanese and English. The footer pairs the English weekday with the day’s Rokuyō (六曜).

![Tsukigoyomi pages for May 7, September 15 and November 8, 2027. The ivory sheets show the Moon above the seasonal readings on a deep indigo board.](docs/tsukigoyomi-pages.png)

Choose **Tsukigoyomi** in the Mac menu bar or the paintbrush menu on iPhone and iPad. For the November page shown above, open **Go to Date…** and select November 8, 2027. The page marks the start of winter (立冬) with “Sasanqua camellias open” (山茶始開).

Each of the 24 solar terms contains three microseasons. A new microseason begins on the Japanese civil date when the apparent Sun crosses the next five-degree division. The readings work offline from 1901 through 2100. Full-page widgets carry the printed footer, while smaller widgets and CarPlay show the date, moon phase, and seasonal reading. [Print reference](https://www.543life.com/i/1000000021001) · [Japanese calendar data](https://eco.mtk.nao.ac.jp/koyomi/yoko/)

[Release notes](CHANGELOG.md)

## Build from a clone

Version 1.03 was built with Xcode 27.3 and Swift 6.4.4. The targets run on macOS 27.0 and iOS or iPadOS 27.1 or later. The repository includes the daily engine and its offline data, so package resolution requires only the files in this checkout.

The page animation uses Metal shaders. If the Metal toolchain is missing, install it with `xcodebuild -downloadComponent metaltoolchain`.

Open `TungShingDaily.xcodeproj`. Choose **TungShingDaily** for Mac or **TungShingMobile** for an iPhone or iPad simulator. The Xcode project is checked in. If you change target membership or project settings, regenerate it with `xcodegen generate`.

You can build both targets from the command line without an Apple developer team.

```sh
xcodebuild -project TungShingDaily.xcodeproj -scheme TungShingDaily \
  -destination 'platform=macOS' CODE_SIGN_ENTITLEMENTS= build

xcodebuild -project TungShingDaily.xcodeproj -scheme TungShingMobile \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

For device installation and shared app/widget preferences, configure your Apple development team and signing in Xcode. Set `PAPER_ALMANAC_BUNDLE_ID` to your registered app identifier and `PAPER_ALMANAC_APP_GROUP` to the group shared by the app and widget. Use the group registered for the target platform. The widget appends `.widget` to the app identifier. The app uses its local preferences when a shared App Group is unavailable.

### Release archives

Create one **TungShingMobile** archive for iPhone and iPad and a separate **TungShingDaily** archive for Mac. Pass `DEVELOPMENT_TEAM=<team-id>` and `CODE_SIGN_STYLE=Automatic` along with the app identifier and platform-specific group. Use `CODE_SIGN_IDENTITY="Apple Development"` for iOS and `PAPER_ALMANAC_MAC_SIGNING_IDENTITY="Apple Development"` for Mac. The Mac setting limits signing to the app and widget so Swift Package Manager’s data bundles remain unsigned inside their enclosing targets.

Set both `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` when archiving. For [version 1.03](CHANGELOG.md), use `MARKETING_VERSION=1.03 CURRENT_PROJECT_VERSION=42` on both platforms. These values override the development defaults for each app and its widget. Increment the build number for the next upload.

### Reference pages

Run `swift run DailyProof --export /path/to/output` to render the three reference dates without launching the app.

## License and attribution

Paper Almanac and the included daily engine are MIT-licensed. See the separate notices for the fonts, proverbs, engine data, and artwork. [MIT License](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [Daily engine](Engine/README.md) · [Pluk’s MIT notice](Shared/Himekuri-LICENSE.txt)
