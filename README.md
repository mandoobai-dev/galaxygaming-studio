# Games Studio · استوديو الألعاب

An Android app that runs a small game studio on one phone. Five departments work in a fixed order on a project you describe, each one writing into a shared project manifest, and the app then commits the result to your own GitHub repository, where GitHub Actions builds an installable APK.

There is no account, no server of ours and no subscription. You bring your own model keys, they stay on the phone, and the code the app produces is yours.

---

## What it is

Games Studio is a Flutter app for Android. It does not draw a game for you and it does not pretend to. It runs a chain of five AI departments, each with its own job, its own model provider and its own honest limits, and it keeps the output of every one of them in a form you can read, edit, rebuild and publish.

Everything the app knows about a project lives in a **shared manifest**: ten fixed slots (idea, core loop, controls, technical decisions, visual direction, palette, assets, audio, screens, risks). A department reads the slots of the departments before it and may write only its own slots. That is how five separate model calls stay one coherent project instead of five unrelated essays.

The app never claims work it did not do. Where a department is weaker than the others, the interface says so before you spend a request on it.

## What it does

- **Five departments, one fixed order.** Design, code, art, audio, then quality and production. Each department receives the outputs of the ones before it, plus the shared style sheet and reference image where its work is visual.
- **Plan before spending.** Before a full run the app lists what each department will do and how many provider requests it will cost. Nothing is sent until you press start.
- **One department or all five.** You can rerun a single department with your own instruction, or rebuild everything.
- **Review rounds.** The quality department writes notes for each department separately. Each department then revises only its own work, on its own notes. Departments with no notes are not touched and no request is spent on them.
- **Snapshots.** Every rebuild saves the previous version first, so you can go back to any of them.
- **Per-department attachments.** Text, code, a zipped project, reference images, audio files or screenshots, filed against the department that should see them. Images go to the providers that read images, audio to the one provider that reads audio.
- **Build on GitHub.** The app commits the generated game and a workflow file into your private work repository, dispatches the build, watches the run, and gives you the release link and the APK link when it lands.
- **Failure diagnosis.** If the build fails, the app takes the workflow log, asks the quality department's provider what broke, and offers to add that diagnosis to the code department's instruction.
- **Publishing pack.** On every project page: an Arabic summary, an English summary, a copy-ready Facebook post, and a share button that opens the phone's own share sheet. All of it is assembled from the departments' own outputs. The app never posts anywhere and never reads comments.
- **Asset library.** Curated CC0 and free-licence assets (3D, audio, 2D art, fonts including Arabic, templates) with the licence read from the source page and shown next to each entry. An asset whose licence was not read is not in the library.
- **Local lock.** A four-digit PIN, optionally with fingerprint, to open the app. No account, no username, no server. The PIN is never stored as typed; only a SHA-256 fingerprint with a random salt is kept on the device.
- **Voice.** Dictate an instruction and hear a short spoken summary of an answer. Both run on the phone's own speech engine, with no cloud service and no key.
- **Projects on the phone.** Projects are stored locally, can be exported and imported as JSON, and can be restored from your GitHub work repository.
- **Update check.** The app reads the public release list of this repository and tells you when a newer build exists.

## The five departments

| # | Department | What it is for | Writes | Default provider | Stands where it stands |
|---|---|---|---|---|---|
| ١ | تصميم اللعبة · Game design | Turns an idea into a short, buildable design: one-line idea, the core loop (what the player does every ten seconds), progression, economy, and what must be left to the owner. The final taste call is the owner's. | idea, loop, controls | ChatGPT · OpenAI | Works |
| ٢ | البرمجة والتطوير · Code and development | From the design, writes the project file list, a complete `main.dart` that runs with no external packages, and how to run it. | tech | Claude · Anthropic | Works, the strongest department |
| ٣ | الفن والرسومات · Art | Visual direction in three words, a six-value palette, an asset list marking what is ready-made CC0 and what needs drawing, and three store screenshot descriptions. Ready assets and interfaces are its strength; drawing from scratch and complex animation are not. | style, palette, assets | Gemini · Google | Partial |
| ٤ | المؤثرات والموتيفات · Audio | Sound mood, an effects list with a free CC0 source per event, and one musical motif described (instruments, tempo, when it rises). Free sources, not custom music. | audio | DeepSeek | Partial |
| ٥ | الجودة والإنتاج والتسويق · Quality, production and marketing | Production schedule by stage, a QA checklist of at most twelve items, the store text in Arabic and English, and three short ad ideas. It states plainly that campaigns and download acquisition are the owner's job. | screens, risks | Custom OpenAI-compatible endpoint | Partial |

The department order is fixed because each one reads the one before it. Merging generated code from parallel writers is the cost this design refuses to pay; art and audio are the only pair that could run together, and that is not implemented yet.

## Bring your own keys

The app ships with no keys and calls no service of ours. Each department is assigned a provider, and you paste that provider's own key.

| Provider | Default model | Default endpoint | Reads images | Reads audio |
|---|---|---|---|---|
| ChatGPT · OpenAI | `gpt-4o-mini` | `https://api.openai.com/v1` | yes | no |
| Claude · Anthropic | `claude-sonnet-4-5` | `https://api.anthropic.com/v1` | yes | no |
| Gemini · Google | `gemini-2.5-flash` | `https://generativelanguage.googleapis.com/v1beta` | yes | yes |
| DeepSeek | `deepseek-chat` | `https://api.deepseek.com/v1` | no | no |
| Custom | your choice | your choice | no | no |

- **Custom endpoints** cover any service that speaks the OpenAI chat format. A name, a base URL, a key and a model id are all it needs. Manus is not supported through this slot: it has no public API key, and the app says so in the field rather than letting you paste something that will fail.
- **Model ids are editable.** The defaults above are what the app suggests, not what it locks you into. Every provider row accepts any model id the provider serves, and custom rows are added by hand.
- **Assignment is per department.** You can move any department to any provider, and reset to the defaults.
- **No key, no problem.** A department without a ready provider runs in demo mode and produces a clearly marked sample, so the whole chain can be walked through before you pay anyone anything.
- **Where keys live.** Keys are kept in the app's private storage on the phone and are sent only to the provider they belong to, in the request for that department. They are not encrypted with a separate key and they are not sent to us, because there is no us to send them to. Anyone holding an unlocked phone with the app installed can read them, which is the reason the local lock exists.
- **Spending awareness.** The app counts requests per provider and shows a daily cap you set, with a suggested default of 200 for Gemini's free tier. Gemini's free tier uses your content to improve Google's products; the app says that next to the key field, before you paste anything.

## GitHub, and the two repositories

The app needs one personal access token and two repositories:

- **A public code repository** (this one) holds the app's own source. Public because GitHub Actions minutes are free and unlimited on public repositories.
- **A private work repository** holds your projects, the games the app generates, and their build workflows. It is created private by the app and cannot be flipped to public from inside the app.

The token needs, on those two repositories only: **Contents** (read and write), **Actions** (read and write) and **Workflows** (read and write). Nothing else. A fine-grained token scoped to these two repositories is the intended shape; a classic token with broad scopes is more than the app needs.

## How to build it

Requirements: Flutter 3.50.3 (stable) with Dart 3.14, JDK 17, and the Android SDK. The project targets Android 7.0 (API 24) and up.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

The widget and unit suite under `test/` runs without a device and without any key. It covers the manifest slot rules, the department chain, the review loop, the publish pack wording, the lock hash, GitHub repository file planning, the asset library licences and the golden renders of every main screen.

Release signing: if `android/key.properties` exists, release builds are signed with that keystore. Without it they are signed with the debug key, which is fine for testing and not acceptable for Google Play.

**Cloud builds.** `.github/workflows/build-studio-apk.yml` builds the APK and the AAB on every push to `main` that touches `lib/`, `pubspec.yaml` or `android/`, and publishes both as a release tagged `studio-<run number>`. `.github/workflows/build-game-demo.yml` builds the demo game under `games/demo/` the same way. Both use Flutter 3.50.3 and JDK 17, so a local build and a cloud build match.

## Screenshots

These are renders produced by the widget test suite (golden files under `test/goldens/`), not mockups. Regenerate them with `flutter test --update-goldens` after an intentional interface change.

| Studio home | Project and publishing pack | Shared manifest |
|---|---|---|
| ![Studio home](test/goldens/home.png) | ![Project page with the publishing card](test/goldens/project-publish.png) | ![Shared manifest card](test/goldens/project-manifest.png) |

| Local lock | GitHub and keys settings | Asset library |
|---|---|---|
| ![Lock screen](test/goldens/lock-screen.png) | ![GitHub settings](test/goldens/settings-github.png) | ![Asset library](test/goldens/library.png) |

The interface in these renders is Arabic, which is the app's first language. An English interface switch exists and is described below.

## What it does not do yet

An honest list, in the app's own spirit:

- **The English interface is incomplete.** The strings table (`lib/l10n.dart`, 114 entries) and the persisted switch are in place, and the home and onboarding screens are converted. Every other screen still shows Arabic. Department prompts and department outputs are Arabic by design and are not translated.
- **It makes games, not apps.** Project types beyond games (productivity apps, tools) are not implemented; the department contracts, the manifest slots and the workflow assume a game.
- **No automatic store screenshots.** The art department writes descriptions of store screenshots; nothing renders them from a build.
- **No store listing pack and no one-press release.** Publishing stops at an APK and an AAB attached to a GitHub release. Google Play metadata, the listing form and the upload are manual.
- **No build gate.** CI runs `flutter analyze` and `flutter test`, but their failures do not fail the build, so a release can be published with failing tests. This is the next item on the list.
- **No signing key management.** The app does not create, back up or rotate an upload key, and a lost key is lost. Play App Signing is the recommended path.
- **Nothing is posted anywhere.** The Facebook text is text to copy; the app has no posting integration and never reads comments.
- **No download acquisition.** No agent in the app brings users. The app says this in its own limits screen instead of promising it.
- **Departments run strictly one after another.** Art and audio running together is designed but not built.
- **Android only.** No iOS target, no web target, no desktop target.
- **PIN attempts are not rate-limited.** The four-digit PIN is hashed and salted, but there is no attempt counter or delay after wrong entries.
- **Voice depends on the phone.** Speech recognition needs an Arabic speech engine installed on the device; where there is none, the app says so and dictation is unavailable.

## Contributing

See `CONTRIBUTING.md`. Short version: this is a personal project published for reading and learning. Issues and pull requests are welcome, there is no support promise, and no pull request will be merged without the test suite passing.

## Licence

MIT. See `LICENCE`.

---

# النسخة العربية

تطبيق أندرويد يُشغّل استوديو ألعاب صغيرًا على هاتف واحد. تعمل فيه خمسة أقسام بترتيب ثابت على مشروع تصفه، ويكتب كل قسم في البيان المشترك للمشروع، ثم يحفظ التطبيق النتيجة في مستودع GitHub الخاص بك، حيث يبني GitHub Actions ملف APK قابلًا للتركيب.

لا حساب، ولا خادم لنا، ولا اشتراك. أنت تجلب مفاتيح المزوّدين، وتبقى على الهاتف، والكود الذي ينتجه التطبيق ملكك.

## ما هو التطبيق

تطبيق مكتوب بـ Flutter لأندرويد. لا يرسم اللعبة عنك ولا يدّعي ذلك. يشغّل سلسلة من خمسة أقسام ذكاء اصطناعي، لكل قسم عمله ومزوّده وحدوده المعلنة، ويحفظ مخرجات كل قسم في شكل يمكنك قراءته وتعديله وإعادة بناءه ونشره.

كل ما يعرفه التطبيق عن المشروع يسكن في **بيان مشترك**: عشر خانات ثابتة (الفكرة، الحلقة الأساسية، التحكم، القرارات التقنية، الاتجاه البصري، الألوان، الأصول، الصوت، الشاشات، المخاطر). يقرأ القسم خانات الأقسام التي سبقته، ولا يكتب إلا في خاناته هو. وبهذا تبقى خمسة طلبات مستقلة مشروعًا واحدًا متماسكًا، لا خمسة نصوص منفصلة.

ولا ينسب التطبيق إلى نفسه عملًا لم يقم به. وحيث يكون قسم أضعف من غيره، تقول الواجهة ذلك قبل أن تصرف عليه طلبًا.

## ما يفعله

- **خمسة أقسام بترتيب ثابت.** التصميم، فالبرمجة، فالفن، فالصوت، فالجودة والإنتاج. يتلقى كل قسم مخرجات من قبله، ومعها ورقة الأسلوب والصورة المرجعية حيث كان عمله بصريًّا.
- **خطة قبل الصرف.** قبل البناء الكامل يعرض التطبيق ما ينوي كل قسم عمله وعدد الطلبات التي سيكلّفها. ولا يُرسل شيء قبل أن تضغط البدء.
- **قسم واحد أو الخمسة.** يمكنك إعادة تشغيل قسم واحد بتوجيه منك، أو إعادة بناء الكل.
- **جولات المراجعة.** يكتب قسم الجودة ملاحظات لكل قسم على حدة، ثم يعدّل كل قسم عمله هو وحده على ملاحظاته هو. والأقسام التي لم تصلها ملاحظات لا تُمسّ ولا يُصرف عليها طلب.
- **نسخ محفوظة.** كل إعادة بناء تحفظ النسخة السابقة أولًا، فترجع إلى أي نسخة شئت.
- **مرفقات لكل قسم.** نصوص وكود ومشروع مضغوط وصور مرجعية وملفات صوت ولقطات شاشة، تُرفق بالقسم الذي ينبغي أن يراها. تذهب الصور إلى المزوّدين الذين يقرأون الصور، والصوت إلى المزوّد الوحيد الذي يقرأ الصوت.
- **البناء على GitHub.** يحفظ التطبيق اللعبة الناتجة وملف سير العمل في مستودع عملك الخاص، ويطلق البناء، ويتابع التشغيل، ويعطيك رابط الإصدار ورابط الـAPK حين يصل.
- **تحليل الفشل.** إذا فشل البناء أخذ التطبيق سجل التشغيل وسأل مزوّد قسم الجودة عمّا انكسر، وعرض إضافة هذا التشخيص إلى توجيه قسم البرمجة.
- **حزمة النشر.** في كل صفحة مشروع: ملخص بالعربية، وملخص بالإنجليزية، ونص جاهز للنسخ إلى فيسبوك، وزر مشاركة يفتح قائمة المشاركة في الهاتف. كل ذلك مركّب من مخرجات الأقسام نفسها. ولا ينشر التطبيق شيئًا بنفسه ولا يقرأ تعليقات.
- **مكتبة الأصول.** أصول مختارة بتراخيص CC0 ومجانية (موديلات ثلاثية الأبعاد، صوت، فن ثنائي الأبعاد، خطوط ومنها العربية، قوالب)، مقروء ترخيص كل واحد من صفحة مصدره ومعروض بجانبه. وكل أصل لم يُقرأ ترخيصه ليس في المكتبة.
- **قفل محلي.** رمز من أربعة أرقام، وبصمة اختياريًا، لفتح التطبيق. لا حساب ولا اسم مستخدم ولا خادم. والرمز لا يُخزَّن كما كُتب؛ يُخزَّن بصمة SHA-256 مع ملح عشوائي على الجهاز.
- **الصوت.** تملي التوجيه بصوتك وتسمع ملخصًا قصيرًا للجواب. الاثنان يعملان على محرّك الكلام في الهاتف نفسه، بلا خدمة سحابية وبلا مفتاح.
- **المشاريع على الهاتف.** تُحفظ المشاريع محليًّا، وتُصدَّر وتُستورد كنص JSON، وتُسترجع من مستودع عملك على GitHub.
- **فحص التحديث.** يقرأ التطبيق قائمة إصدارات هذا المستودع العام وينبّهك إذا وُجد بناء أحدث.

## الأقسام الخمسة

| # | القسم | ما هو له | يكتب | المزوّد الافتراضي | موقفه |
|---|---|---|---|---|---|
| ١ | تصميم اللعبة | يحوّل الفكرة إلى تصميم قصير قابل للتنفيذ: الفكرة في جملة، والحلقة الأساسية (ما يفعله اللاعب كل عشر ثوانٍ)، والتقدّم، والاقتصاد، وما يجب أن يُترك لصاحب المشروع. والذوق النهائي لك. | الفكرة، الحلقة، التحكم | ChatGPT · OpenAI | يعمل |
| ٢ | البرمجة والتطوير | من وثيقة التصميم يكتب قائمة ملفات المشروع، وكود `main.dart` كاملًا يشتغل بلا حزم خارجية، وكيف يُشغَّل. | القرارات التقنية | Claude · Anthropic | يعمل، وهو أقوى الأقسام |
| ٣ | الفن والرسومات | اتجاه بصري بثلاث كلمات، ولوحة ألوان بست قيم، وقائمة أصول تبيّن الجاهز منها بترخيص CC0 وما يحتاج رسمًا، وثلاثة أوصاف لقطات شاشة للمتجر. الأصول الجاهزة والواجهات نقطة قوته، والرسم من الصفر والأنيميشن المعقّد ليسا كذلك. | الاتجاه البصري، الألوان، الأصول | Gemini · Google | جزئي |
| ٤ | المؤثرات والموتيفات | مزاج الصوت، وقائمة مؤثرات لكل حدث مع مصدر مجاني، وموتيف موسيقي واحد موصوف (الآلات، السرعة، متى يرتفع). مصادر مجانية، لا موسيقى مخصصة. | الصوت | DeepSeek | جزئي |
| ٥ | الجودة والإنتاج والتسويق | جدول إنتاج بالمراحل، وقائمة فحص جودة لا تتجاوز اثني عشر بندًا، ونص صفحة المتجر بالعربية والإنجليزية، وثلاث أفكار إعلانية قصيرة. ويذكر صراحة أن الحملات وجلب التنزيلات مسؤولية صاحب المشروع. | الشاشات، المخاطر | رابط مخصص متوافق مع OpenAI | جزئي |

ترتيب الأقسام ثابت لأن كل قسم يقرأ ما قبله. ودمج كود مكتوب بالتوازي هو الثمن الذي يرفض هذا التصميم دفعه؛ والفن والصوت هما الزوج الوحيد القابل للتشغيل معًا، وذلك غير مبني بعد.

## مفاتيحك الخاصة

لا يأتي التطبيق بأي مفتاح، ولا يتصل بأي خدمة لنا. لكل قسم مزوّده، وأنت تلصق مفتاح ذلك المزوّد.

| المزوّد | الموديل الافتراضي | العنوان الافتراضي | يقرأ الصور | يقرأ الصوت |
|---|---|---|---|---|
| ChatGPT · OpenAI | `gpt-4o-mini` | `https://api.openai.com/v1` | نعم | لا |
| Claude · Anthropic | `claude-sonnet-4-5` | `https://api.anthropic.com/v1` | نعم | لا |
| Gemini · Google | `gemini-2.5-flash` | `https://generativelanguage.googleapis.com/v1beta` | نعم | نعم |
| DeepSeek | `deepseek-chat` | `https://api.deepseek.com/v1` | لا | لا |
| مخصص | ما تختاره | ما تختاره | لا | لا |

- **العنوان المخصص** يخدم أي خدمة تتحدث صيغة محادثة OpenAI. يكفيه اسم وعنوان ومفتاح ومعرّف موديل. وManus غير مدعوم في هذه الخانة: لا يملك مفتاح API عامًّا، والتطبيق يقول ذلك في الخانة نفسها بدل أن يقبل مفتاحًا سيفشل.
- **معرّف الموديل قابل للتعديل.** القيم أعلاه اقتراح لا قيد. كل صف مزوّد يقبل أي معرّف موديل يخدمه المزوّد، والصفوف المخصصة تُضاف يدويًا.
- **التوزيع لكل قسم.** تنقل أي قسم إلى أي مزوّد، وترجع إلى الافتراضي متى شئت.
- **بلا مفتاح لا مشكلة.** القسم الذي لا مزوّد جاهز له يعمل بنسخة تجريبية موسومة بوضوح، فتسير على السلسلة كاملة قبل أن تدفع لأحد.
- **أين تعيش المفاتيح.** تُحفظ في مساحة التطبيق الخاصة على الهاتف، ولا تُرسل إلا إلى المزوّد الذي تخصه، في طلب ذلك القسم. وهي غير مشفّرة بمفتاح منفصل، ولا تُرسل إلينا لأن لا «إلينا» تُرسل إليه. ومن يملك هاتفًا مفتوحًا عليه التطبيق يستطيع قراءتها، ولهذا وُجد القفل المحلي.
- **الوعي بالصرف.** يعدّ التطبيق الطلبات لكل مزوّد ويعرض سقفًا يوميًّا تضبطه، مع اقتراح 200 طلب على الطبقة المجانية من Gemini. والطبقة المجانية من Gemini تستخدم محتواك لتحسين منتجات Google، ويقول التطبيق ذلك بجانب خانة المفتاح قبل أن تلصق شيئًا.

## GitHub والمستودعان

يحتاج التطبيق توكن وصول شخصيًّا ومستودعين:

- **مستودع كود عام** (هذا المستودع) يحمل مصدر التطبيق. عام لأن دقائق GitHub Actions مجانية بلا حد في المستودعات العامة.
- **مستودع عمل خاص** يحمل مشاريعك والألعاب التي يولّدها التطبيق وسير عمل بنائها. ينشئه التطبيق خاصًّا، ولا يمكن قلبه إلى عام من داخله.

يحتاج التوكن، على هذين المستودعين وحدهما: **Contents** قراءة وكتابة، و**Actions** قراءة وكتابة، و**Workflows** قراءة وكتابة. لا شيء غيرها. والشكل المقصود توكن دقيق التحديد محصور بهذين المستودعين؛ والتوكن الكلاسيكي الواسع أكثر مما يحتاجه التطبيق.

## كيف يُبنى

المتطلبات: Flutter 3.50.3 (stable) مع Dart 3.14، وJDK 17، وحزمة تطوير أندرويد. المشروع يستهدف أندرويد 7.0 (API 24) وما بعده.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

حزمة الاختبارات تحت `test/` تعمل بلا جهاز وبلا أي مفتاح. وتغطي قواعد خانات البيان، وسلسلة الأقسام، وجولة المراجعة، وصياغة حزمة النشر، وبصمة القفل، وتخطيط ملفات مستودع GitHub، وتراخيص مكتبة الأصول، واللقطات المرجعية لكل شاشة رئيسية.

توقيع الإصدار: إذا وُجد `android/key.properties` وُقّع الإصدار بمفتاح ذلك المستودع. وبلا وجوده يُوقَّع بمفتاح التنقيح، وهو صالح للتجربة وغير مقبول في Google Play.

**البناء السحابي.** يبني `.github/workflows/build-studio-apk.yml` ملفي APK وAAB عند كل دفع إلى `main` يمسّ `lib/` أو `pubspec.yaml` أو `android/`، وينشرهما إصدارًا بوسم `studio-<رقم التشغيل>`. ويبني `.github/workflows/build-game-demo.yml` اللعبة التجريبية تحت `games/demo/` بالطريقة نفسها. كلاهما على Flutter 3.50.3 وJDK 17، فيتطابق البناء المحلي والسحابي.

## اللقطات

هذه صور أنتجتها حزمة اختبارات الواجهة (ملفات مرجعية تحت `test/goldens/`)، لا نماذج مرسومة. تُحدَّث بـ `flutter test --update-goldens` بعد كل تغيير مقصود في الواجهة.

| الرئيسية | صفحة المشروع وحزمة النشر | البيان المشترك |
|---|---|---|
| ![الرئيسية](test/goldens/home.png) | ![صفحة المشروع](test/goldens/project-publish.png) | ![البيان المشترك](test/goldens/project-manifest.png) |

| القفل المحلي | إعدادات GitHub والمفاتيح | مكتبة الأصول |
|---|---|---|
| ![شاشة القفل](test/goldens/lock-screen.png) | ![إعدادات GitHub](test/goldens/settings-github.png) | ![مكتبة الأصول](test/goldens/library.png) |

## ما لا يفعله بعد

قائمة صريحة، بروح التطبيق نفسه:

- **الواجهة الإنجليزية غير مكتملة.** جدول النصوص (`lib/l10n.dart`، 114 مدخلًا) والمفتاح المحفوظ موجودان، وشاشتا الرئيسية والبداية محوّلتان. أما بقية الشاشات فما زالت عربية. وتوجيهات الأقسام ومخرجاتها عربية بحكم التصميم ولا تُترجم.
- **يصنع ألعابًا لا تطبيقات.** أنواع المشاريع غير الألعاب (تطبيقات إنتاجية وأدوات) غير مبنية؛ عقود الأقسام وخانات البيان وسير العمل تفترض لعبة.
- **لا لقطات متجر تلقائية.** قسم الفن يكتب أوصاف لقطات المتجر، ولا شيء يرسمها من بناء.
- **لا حزمة صفحة متجر ولا رفع بضغطة.** النشر يتوقف عند APK وAAB مرفقين بإصدار على GitHub. وبيانات Google Play ونموذج الصفحة والرفع كلها يدوية.
- **لا بوابة بناء.** يشغّل التكامل `flutter analyze` و`flutter test`، لكن فشلهما لا يُفشل البناء، فقد يُنشر إصدار واختباراته فاشلة. وهذا البند التالي في القائمة.
- **لا إدارة لمفتاح التوقيع.** لا ينشئ التطبيق مفتاح رفع ولا ينسخه احتياطيًّا ولا يدوّره، والمفتاح المفقود مفقود. والمسار الموصى به هو Play App Signing.
- **لا ينشر شيئًا في أي مكان.** نص فيسبوك نصٌّ للنسخ؛ لا تكامل نشر في التطبيق ولا قراءة تعليقات.
- **لا جلب تنزيلات.** لا وكيل في التطبيق يجلب مستخدمين. والتطبيق يقول ذلك في شاشة حدوده بدل أن يعد به.
- **الأقسام تعمل واحدًا بعد الآخر تمامًا.** تشغيل الفن والصوت معًا مصمَّم وغير مبني.
- **أندرويد فقط.** لا هدف لـ iOS ولا للويب ولا لسطح المكتب.
- **محاولات الرمز غير محدودة.** رمز الأربعة أرقام مجزّأ ومملّح، لكن لا عدّاد محاولات ولا تأخير بعد الإدخال الخاطئ.
- **الصوت يعتمد على الهاتف.** يحتاج التعرّف على الكلام إلى محرّك كلام عربي مثبّت على الجهاز؛ وحيث لا يوجد يقول التطبيق ذلك ويتعذّر الإملاء.

## المساهمة

انظر `CONTRIBUTING.md`. باختصار: هذا مشروع شخصي نُشر للقراءة والتعلّم. المسائل وطلبات الدمج مرحّب بها، ولا وعد بدعم، ولا يُدمج طلب قبل نجاح حزمة الاختبارات.

## الترخيص

MIT. انظر `LICENCE`.
