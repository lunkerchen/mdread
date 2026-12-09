# MDRead

[繁體中文](../README.md) · [English](../README.en.md) · [简体中文](README.zh-Hans.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português (Brasil)](README.pt-BR.md) · [Italiano](README.it.md) · [Русский](README.ru.md) · [Türkçe](README.tr.md) · [Nederlands](README.nl.md) · [Bahasa Indonesia](README.id.md) · [Tiếng Việt](README.vi.md) · [العربية](README.ar.md)

<div dir="rtl">

عارض Markdown للقراءة فقط على macOS: عناوين وجداول ومخططات Mermaid وتلوين الشيفرة ومعادلات KaTeX، كلها تُعرض محليًا.

## الميزات

- Markdown بنمط GitHub: جداول وقوائم مهام وهوامش سفلية
- مخططات Mermaid مع التحريك والتكبير بملء الشاشة
- تلوين الشيفرة (أكثر من 190 لغة) مع النسخ عند تمرير المؤشر
- معادلات KaTeX، ضمن السطر ومنفصلة
- شريط جانبي للمخطط متزامن مع التمرير مع عدد الكلمات ووقت القراءة
- إعادة تحميل تلقائية عند تغيّر الملف
- تصدير إلى ملف PDF واحد متصل
- سمتان فاتحة وداكنة؛ الخط والحجم وارتفاع السطر وطوله قابلة للضبط
- النظرة السريعة: اضغط على مفتاح المسافة في Finder
- 16 لغة للواجهة مع تبديل فوري
- يعمل دون اتصال بالكامل: بلا أي طلبات شبكة

</div>

## لقطات الشاشة

![MDRead light](../assets/screens/reader-light.png)

![MDRead dark](../assets/screens/reader-dark.png)

![KaTeX](../assets/screens/math-light.png)

![Settings](../assets/screens/settings-general.png)

![Settings](../assets/screens/settings-reading.png)

![Quick Look](../assets/screens/quicklook-math.png)

![日本語](../assets/screens/lang-ja.png)

![العربية](../assets/screens/lang-ar.png)

## البناء

```bash
brew install xcodegen
./scripts/smoke.sh
```

يتطلب macOS 14 أو أحدث وXcode 16 أو أحدث.

## الترخيص

صدر بموجب ترخيص MIT. وتحتفظ مكتبات Mermaid وKaTeX وhighlight.js المضمّنة بتراخيصها الخاصة. [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## الوثائق الكاملة

[繁體中文](../README.md) · [English](../README.en.md)
