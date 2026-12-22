# Paper Almanac changelog

## 1.03 · Build 42

- Find dates by activity with **Find a Date…** in the Mac menu or the magnifying glass on iPhone and iPad pages with Do and Avoid lists. Search in English or Chinese and compare up to twelve months of Do and Avoid dates in the selected print style.
- Choose **Convert Lunar Date…** to turn a Chinese lunar date, including a leap month, into a Gregorian date and open it on the pad.
- The paper feels a little stiffer as it curls. A partly torn sheet hangs from the remaining binding, with fine paper fibers on both edges. The curl and shadows follow the loose edge as the paper settles. A tear survives app restarts until you pull the page off or **Auto Change Date** advances the calendar.
- On iPhone and iPad, the calendar stays the same size during a partial tear. Pick up any visible corner to continue pulling, even beyond the edge of the pad.

## 1.02 · Build 38 · Submitted December 16, 2026

- On Mac, iPhone, and iPad, the page now curls in 3D around your grip. Lift either bottom corner straight up to peek at the next day, then let go to put the page back.
- Pull diagonally across the page or tug down on the date to tear along the binding. You can stop halfway and finish with another pull. Releasing the detached page advances the calendar by one day.
- The sound of the tear and haptic feedback on supported devices follow the paper as it separates. **Reduce Motion** keeps the gestures and skips the animation.
- Fixed a translucent gray rectangle around the moving page. The shadow now follows the paper as it lifts.

## 1.01

- The iPhone StandBy widget uses the compact, background-free reading in Night Mode, with the red tint supplied by iOS.
- On Mac, the calendar now handles midnight, wake, and clock or time zone changes on the main thread.

## 1.0

- Added **Support** and **Privacy Policy** links in About and included privacy manifests in the apps and widgets.
- On Mac, the calendar stays available on regular desktops, hides when another app goes full screen on its display, and returns when you leave full screen.
- On Mac, a binding strip or backing board placed against a screen edge keeps its position when you resize the calendar or reopen the app.
- The large-text reading view on iPhone and iPad has a **Tear to next day** button. With **Auto Change Date** off, it advances the held date and saves it across relaunches.
- The app checks location access when it opens or returns to the foreground. If permission was revoked, it clears the coordinates saved for Tsukikage and refreshes its widgets, regardless of the selected app theme.

## 0.3.2 · November 19, 2026

- Added a landscape layout for the fully and partially open iPhone Duo. The calendar keeps its outer-display size and position on the right, including across relaunches, with a compact menu on the left.
- The Duo menu uses theme-matched typography, gray checkboxes, tighter row spacing, and a single divider below About. When closed, its theme button sits beneath the Wi-Fi indicator on the right.
- Changed the iPhone and iPad theme menu icon to `paintbrush.pointed.fill`.

## 0.3.0 · November 19, 2026

- Fixed clipping on the right edge of the Tsukikage day number on iPhone and iPad.
- Each Mac, iPhone, and iPad widget can follow the app’s theme or keep its own. New and existing widgets default to **Follow App Theme**.
- Selecting **Do** or **Avoid** on a widget now opens the calendar page for the displayed date. Select either list inside the app to read it in full.

- Combined Desk Ledger and Almanac Columns into **Twin Pillars**. A single fine line separates the three date columns from the Do and Avoid lists. Either previous theme selection opens Twin Pillars.

- Added **Lịch Việt**, a Vietnamese tear-off calendar with lunar dates, festivals, Can Chi, auspicious hours, and illustrated daily zodiac animals. It is available on Mac, iPhone, iPad, and widgets.
- Updated the Wadscorp logo and source credits in About.
- On Mac, the calendar can be dragged up to the menu bar and toward the screen edges. Switching themes keeps the visible top-left corner in place. Fixed clipped date numerals in Lịch Việt and Fuji.

- Added **Kin’un**, a yellow Japanese tear-off calendar for Mac, iPhone, iPad, and widgets. A gilt octagonal mirror sits on the backing board. Vermilion gourds and rice sprigs mark 一粒万倍日 on the printed page.
- On Mac, drag the exposed backing board of **Kin’un** or **Tsukigoyomi** to move the calendar. The binding strip also moves the window, and dragging the sheet lifts it for tearing.
- Added **Tsukigoyomi**, an indigo-backed lunar calendar for Mac, iPhone, iPad and widgets. The page pairs the Moon at noon in Japan with the current solar term, a bilingual microseason reading, and the day’s Rokuyō. CarPlay shows a compact version.
- Added **Illyeok**, a Korean tear-off calendar with patterned date numerals, a lunar date, and 31 proverbs in Korean and English. The theme is available on Mac, iPhone, iPad, and their widgets, including CarPlay.
- Added **Rekichū**, a Japanese tear-off theme for Mac, iPhone, iPad, and widgets including CarPlay. Its full page shows Rokuyō, the old-calendar date, the daily mansion, lunar age, and a traditional tide name.
- Expanded the daily Japanese sayings from 16 to 140. Rekichū shows each saying with its English reading on the full page. Shōwa and Koyomi draw from the same rotation.

- Added **Tsukikage** to the Mac, iPhone, and iPad apps and their widgets. Its stippled lunar disk follows the daily phase. Dark-sky dates feature constellation drawings, and selected spaceflight anniversaries feature illustrated mission notes.
- Tsukikage opens with northern mid-latitude sky notes. Enable **Use Current Location** in the app for a local evening guide. Turning it off clears the saved location.

## 0.2.3 · November 18, 2026

- The new **Extra Large Portrait** widget fills a tall tile with one complete, borderless almanac page in your selected theme. Add it from the Home Screen on iPhone or from Today View on iPad.
- About features the new Wadscorp dog engraving and a matching Times New Roman wordmark. The GitHub link sits beside the Paper Almanac title.

## 0.2.1 · November 18, 2026

- Turn off **Auto Change Date** to hold the current page across midnight and relaunch. Tearing advances the held page one day. **Today** holds the current date when automatic changes are off.
- On iPhone and iPad, the palette groups **Go to Date…**, **Auto Change Date**, and **About**. Tap the large date number or choose **Today** inside the date picker to jump to today.
- On Mac, opening the menu-bar calendar raises the pad. **Auto Change Date** sits below **Calendar Size**, and the quit command reads **Quit**.
- The default theme is named **Yut Lik**. About links to the Paper Almanac source on GitHub.
- The app and widgets build the daily almanac engine and offline data from the included Swift package.
