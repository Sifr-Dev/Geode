<div dir="rtl" align="right">

<p align="center"><img src="assets/brand/product.svg" alt="Geode" width="64" height="64"></p>

# Geode

**مخزن مفتاح/قيمة مرتّب على البايتات، مضمَّن، ينجو من الانهيار، لجافا 25 وما بعده.**

[English](README.md) | **العربية**

## ما هو

Geode محرك تخزين يعمل داخل عملية جافا واحدة ويملك مجلدًا واحدًا على القرص
المحلي. يخزّن مفاتيح بايتية غير فارغة بترتيب معجمي غير موقّع، ويعيد قيمًا
بايتية. لا يوجد خادم ولا بروتوكول شبكة ولا عملية منفصلة تُدار.

يحتفظ المحرك بمجموعة البيانات الحيّة كاملة في الذاكرة كخريطة مرتّبة غير قابلة
للتغيير، وينشر كل نسخة جديدة للقرّاء، ويسجّل كل تعديل في سجل كتابة مسبقة ذرّي
قبل الإقرار به. القراءة بحث في الخريطة داخل الكومة، والكتابة إلحاق واحد يتبعه في
الوضع الافتراضي `fdatasync` واحد. الضغط يعيد كتابة الحالة الحيّة في مقطع
مرتّب محمي باختبار جمع، ثم يبدّل البيان في عملية إعادة تسمية ذرّية واحدة.

يناسب التطبيقات التي تحتاج خريطة مرتّبة صغيرة متينة خاصة بها: فهارس محلية،
سجلات كتابة، حالة نقاط تحقق، بيانات وصفية يجب أن تنجو من قتل العملية. هو
مكوّن تخزين، وليس منتج قاعدة بيانات.

## ضمان المتانة

`SYNC` هو الوضع الافتراضي. عندما يعود `put` أو `delete` أو `write` بنجاح تكون
الدفعة على تخزين ثابت، وقتل العملية أو انقطاع الكهرباء الذي يحترمه الجهاز لا
يزيلها. يصل المخزن إلى تلك الحالة بهذا الترتيب:

1. تُرمَّز الدفعة كإطار واحد في سجل الكتابة المسبقة: الطول، وعدد التعديلات،
   والتعديلات، و`CRC-32` على جسم الإطار.
2. يُلحق الإطار في النهاية المنطقية للسجل داخل نافذة محجوزة مسبقًا، ويُدفع ملف
   السجل بـ `FileChannel.force(false)`.
3. عندها فقط يعود الاستدعاء وتصبح الحالة الجديدة مرئية للقرّاء.

`FLUSH_ONLY` يتجاوز الدفع. تنجو الدفعة من قتل العملية لأنها في مخزن صفحات نظام
التشغيل، ويمكن أن تُفقد عند انقطاع الكهرباء.

الاستعادة مبنية لتطابق الوعد نفسه:

- **الدفعة الكاملة تُعاد.** تُتحقق الإطارات بـ `CRC-32` وتُطبَّق بترتيب الإلحاق.
- **الإلحاق المقطوع يُهمَل.** السجل محجوز مسبقًا وحشوته أصفار، لذلك طول الملف
  ليس مقدار البيانات المكتوبة. الإطار الأخير غير المغطى كاملًا ببايتات مكتوبة
  لم يُقرّ به، فيُسقط.
- **التلف داخل البيانات المكتوبة خطأ قاتل.** الإطار الذي يفشل التحقق داخل
  البايتات التي كُتبت لا يُتخطى بصمت، لأن تخطيه يفقد دفعة مقرّة دون إشارة.
  يفشل الفتح وتبقى البايتات كما هي.
- **الجمع المقطوع يُفرَّق عن البيانات التالفة.** البايتات بعد آخر بايت مكتوب
  حشوة. يُقبل الجمع المقطوع في منتصفه كإلحاق متوقف فقط إذا طابقت البادئة
  المكتوبة الجمع المعاد حسابه، وأي اختلاف آخر تلف.

كل فتح يحفظ الحالة المستعادة في جيل جديد من المقطع والبيان والسجل، لذلك لا
يُلحق المخزن أبدًا بعد ذيل تالف ولا يعيد تطبيق سجل سبق حفظه.

الضغط بالشكل نفسه: يُكتب المقطع والسجل الجديدان ويُدفعان تحت أسماء مؤقتة، ثم
يختار استبدال `MANIFEST` الذرّي الجيل الجديد، ثم يُدفع المجلد. انهيار في أي
لحظة يترك الجيل القديم أو الجديد، ولا يترك خليطًا منهما.

اختبار الانهيار يقتل عملية جافا بـ `SIGKILL` بعد 200 كتابة `SYNC` مقرّة فوق
5,000 مدخلة، ثم يعيد فتح المخزن فيجد كل مدخلة وكل كتابة مقرّة، باستعادة
تستغرق 42.7 مللي ثانية. التفاصيل في
[docs/ar/VERIFICATION.md](docs/ar/VERIFICATION.md).

## البدء السريع

المتطلبات: JDK 25 أو أحدث، وMaven 3.10 أو أحدث.

<div dir="ltr" align="left">

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
mvn -q package
java -jar core/target/geode-0.1.1.jar ./data put greeting hello
java -jar core/target/geode-0.1.1.jar ./data get greeting
```

</div>

الأمر الأخير يطبع `hello`. الأمر `mvn -q package` يشغّل مجموعة الاختبارات
كاملة.

## الاستخدام كمكتبة

الجار مكتفٍ بذاته: لا اعتماديات وقت تشغيل ولا محمّل خدمات. أضف
`core/target/geode-0.1.1.jar` إلى مسار الفئات، أو ثبّت `dev.sifr:geode:0.1.1`
في مستودع Maven المحلي باستخدام `mvn install`.

<div dir="ltr" align="left">

```java
import static java.nio.charset.StandardCharsets.UTF_8;

import dev.sifr.geode.Geode;
import java.nio.file.Path;

public class Example {
    public static void main(String[] args) throws Exception {
        try (Geode db = Geode.open(Path.of("data"))) {
            db.put("hello".getBytes(UTF_8), "world".getBytes(UTF_8));
            System.out.println(new String(db.get("hello".getBytes(UTF_8)).orElseThrow(), UTF_8));
        }
    }
}
```

</div>

هذا البرنامج يطبع `world`. ترجمه بـ
`javac -cp core/target/geode-0.1.1.jar Example.java` وشغّله بـ
`java -cp core/target/geode-0.1.1.jar:. Example`.

الدفعات واللقطات والمسح:

<div dir="ltr" align="left">

```java
import static java.nio.charset.StandardCharsets.UTF_8;
import static java.util.List.of;

import dev.sifr.geode.Entry;
import dev.sifr.geode.Geode;
import dev.sifr.geode.GeodeOptions;
import dev.sifr.geode.Mutation;
import dev.sifr.geode.Scan;
import dev.sifr.geode.Snapshot;
import java.nio.file.Path;

GeodeOptions options = GeodeOptions.builder(Path.of("data"))
        .durability(GeodeOptions.Durability.SYNC)
        .maxLiveBytes(64L * 1024 * 1024)
        .build();

try (Geode db = Geode.open(options)) {
    db.write(of(
            Mutation.put("a".getBytes(UTF_8), "1".getBytes(UTF_8)),
            Mutation.delete("old".getBytes(UTF_8))));

    try (Snapshot snapshot = db.snapshot();
         Scan scan = snapshot.scan("a".getBytes(UTF_8), "z".getBytes(UTF_8), 100)) {
        while (scan.next()) {
            Entry entry = scan.entry();
            // key() وvalue() يعيدان نسختين منفصلتين
        }
    }
}
```

</div>

`write` يطبّق تعديلاته بترتيب التكرار كإطار واحد: إما أن تكون الدفعة كلها
متينة أو لا شيء منها. `put` و`delete` دفعتان من تعديل واحد. اللقطة نقطة زمنية
ثابتة لا تغيّرها الكتابات اللاحقة. المسح يمشي على `[from, to)` بحد غير سالب.
تُنسخ المدخلات عند الدخول، وتُنسخ النتائج عند الخروج.

## سطر الأوامر

<div dir="ltr" align="left">

```text
usage: geode DIRECTORY put KEY VALUE | get KEY | delete KEY | scan FROM TO | compact
```

```sh
java -jar core/target/geode-0.1.1.jar ./data put greeting hello
java -jar core/target/geode-0.1.1.jar ./data get greeting     # hello
java -jar core/target/geode-0.1.1.jar ./data scan a z         # مدخلات سداسية
java -jar core/target/geode-0.1.1.jar ./data delete greeting
java -jar core/target/geode-0.1.1.jar ./data compact
```

</div>

`scan` يطبع المفاتيح والقيم بالتمثيل السداسي، من `FROM` شاملًا إلى `TO` غير
شامل، بحد أقصى 1,000 مدخلة. يخرج `get` بالرمز 3 إذا غاب المفتاح. كل أمر يفتح
المخزن وينفّذ عملية واحدة ويغلقه، وكل فتح ينشئ جيلًا جديدًا، لذلك سطر الأوامر
أداة إدارة وليس محمّل بيانات ضخمة.

## ما ليس هو

- **ليس خادمًا.** لا مقبس ولا بروتوكول نقل ولا خدمة تعمل في الخلفية. Geode
  مكتبة تعمل داخل العملية المستدعية.
- **لا نسخ متماثل.** لا إجماع ولا أتباع ولا تجاوز فشل ولا اتساق بين عقد. مجلد
  واحد يخصّ عملية واحدة في كل وقت، ويُفرض ذلك بعقدة ملف.
- **لا SQL.** لا جداول ولا لغة استعلام ولا ربط ولا فهارس ثانوية. الواجهة خريطة
  مفاتيح بايتية مرتّبة مع مسح محدود.
- **لا تنسيق بين عدة كتّاب.** الكتابة تُسلسل داخل عملية واحدة، والعملية الثانية
  التي تفتح المجلد نفسه تحصل على خطأ.
- **لا معاملات عبر الاستدعاءات.** دفعة `write` واحدة ذرّية. لا يوجد بدء أو
  إتمام أو تراجع يمتد على عدة استدعاءات.
- **لا تشفير ولا توثيق.** احمِ المجلد بأذونات الملفات. `CRC-32` يكشف التلف
  العارض، لا العبث.

## الحدود

القائمة الكاملة في [docs/ar/LIMITS.md](docs/ar/LIMITS.md). أما التي تحدد ملاءمة
Geode فهي:

- مجموعة البيانات الحيّة في الذاكرة، بحد `maxLiveBytes` افتراضي قدره 16 MiB؛
- الضغط يعيد كتابة الحالة الحيّة كاملة ويحجب الكتّاب أثناء عمله؛
- الأجيال القديمة محتفظ بها، فكل فتح وكل ضغط يضيف مقطعًا وسجلًا بحجم 1 MiB إلى
  المجلد؛
- المتانة تعتمد على نظام ملفات يدعم إعادة التسمية الذرّية ودفع المجلد، وعلى
  جهاز يحترم دفع مخزنه المؤقت.

## التوثيق

- [docs/ar/ARCHITECTURE.md](docs/ar/ARCHITECTURE.md): بنية السجل والاستعادة
  والضغط والتزامن.
- [docs/ar/FORMAT.md](docs/ar/FORMAT.md): تنسيق التخزين على مستوى البايت،
  الإصدار 1.
- [docs/ar/VERIFICATION.md](docs/ar/VERIFICATION.md): ما تثبته الاختبارات وكيف
  تشغّلها.
- [docs/ar/BENCHMARKS.md](docs/ar/BENCHMARKS.md): معدلات النقل والزمن المقاسة
  على هذا الجهاز.
- [docs/ar/LIMITS.md](docs/ar/LIMITS.md): حدود التشغيل.
- [CHANGELOG.md](CHANGELOG.md): سجل الإصدارات.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/geode/">Geode</a> · part of <a href="https://sifr.is-a.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## الترخيص

MIT، حقوق النشر 2026 محمد صلاحي. انظر [LICENSE](LICENSE).

</div>
