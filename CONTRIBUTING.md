# Contributing

This is a personal project published for reading and learning. Issues and pull requests are welcome. There is no support promise and no roadmap commitment; anything here can change without notice.

## Before you open a pull request

- Open an issue first for anything larger than a typo or a documentation fix, so the work is not wasted.
- Keep the change focused. One subject per pull request.
- No pull request is merged while `flutter test` fails.

## Checks to run locally

```bash
flutter pub get
flutter analyze
flutter test
```

If you change a screen on purpose, regenerate the golden renders and commit them with the change:

```bash
flutter test --update-goldens
```

## Style

- `dart format` before committing. The project uses `flutter_lints`.
- Comments in the source are in Arabic, like the rest of the project. Public documentation (README, this file) is in English first and Arabic second.
- No new dependency without a reason in the pull request description. The app deliberately keeps its dependency list short.
- Never commit a key, a token, a keystore or a `key.properties` file. The `.gitignore` covers the usual cases; check `git status` before you push.

## What this project will not take

- Anything that posts to a social network, reads comments, or contacts people on the owner's behalf. The app does not do that by design.
- Anything that claims work the app did not do, or softens the honest limits shown in its limits screen.

---

# المساهمة

هذا مشروع شخصي نُشر للقراءة والتعلّم. المسائل وطلبات الدمج مرحّب بها، ولا وعد بدعم ولا التزام بخطة، وكل شيء هنا قابل للتغيير بلا إشعار.

قبل طلب الدمج: افتح مسألة أولًا لأي تغيير أكبر من تصحيح نص، واجعل التغيير محدودًا وموضوعًا واحدًا لكل طلب، ولا يُدمج طلب وحزمة `flutter test` فاشلة. وشغّل `flutter analyze` و`flutter test` محليًّا، وحدّث اللقطات المرجعية بـ `flutter test --update-goldens` إذا غيّرت شاشة عن قصد. ولا تُرفع أبدًا مفاتيح أو توكنات أو ملف توقيع أو `key.properties`.
