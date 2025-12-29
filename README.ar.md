<div dir="rtl" align="right">

# Geode

**مخزن مفتاح/قيمة مرتّب على البايتات، قابل للاستعادة بعد الانهيار، لجافا 25 وما بعده.**

[English](README.md) | **العربية**

## نظرة عامة

Geode محرك تخزين مضمَّن يعمل داخل عملية جافا واحدة، ويخزّن مفاتيح بايتية غير
فارغة بترتيب معجمي. يجمع المحرك سجل كتابة مسبقة (WAL) دفعيًا وذرّيًا، وحالة
مرتّبة غير قابلة للتغيير تُنشر للقرّاء، ولقطات ثابتة، وعمليات مسح محدودة
البُعد، وضغطًا صريحًا، خلف واجهة جافا صغيرة. هو أساس متانة بإصدار `0.x`
لتجارب التخزين، وليس قاعدة بيانات SQL عامة.

أسماء المنتج والمستودع: الاسم البرمجي **Geode**، والمستودع
`Sifr-Dev/Geode`. مسار الحزمة `dev.sifr.geode`، ومعرّف قطعة Maven هو
`dev.sifr:geode`، واسم ملف الجار `geode-<version>.jar`.

## التثبيت والتهيئة

المتطلبات: JDK 25 أو أحدث، وMaven 3.10 أو أحدث.

<div dir="ltr" align="left">

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
mvn clean verify
```

</div>

يُنتج البناء ملفين قابلين للتشغيل: `core/target/geode-*.jar` (المكتبة
وواجهة سطر الأوامر) و`benchmarks/target/geode-benchmarks-0.1.0.jar` (حزمة
قياس JMH مظلَّلة). لا يوجد تثبيت نظامي ولا سكربت تثبيت؛ استخدم الجار مباشرة
أو أضف وحدة `geode` كاعتماد في مشروعك.

لا تُشغّل البناء بأكثر من إصدار JDK في وقت واحد داخل نفس الشجرة؛ حدّد
`JAVA_HOME` صريحًا لكل بناء. الإصدار المستهدف في POM هو 25 (`maven.compiler.release`)،
والمصفوفة المختبَرة في CI هي 25 و27 على Temurin.

## البدء السريع

<div dir="ltr" align="left">

```sh
java -jar core/target/geode-*.jar /tmp/geode-data put greeting hello
java -jar core/target/geode-*.jar /tmp/geode-data get greeting   # hello
java -jar core/target/geode-*.jar /tmp/geode-data scan a z       # hex entries
java -jar core/target/geode-*.jar /tmp/geode-data compact
```

</div>

`scan a z` يطبع كل مفتاح وقيمة بالتمثيل السداسي، لأن القيم بايتات عشوائية.
حدّ المسح في واجهة سطر الأوامر ثابت عند 1000 مدخلة.

استخدام المكتبة:

<div dir="ltr" align="left">

```java
try (Geode db = Geode.open(Path.of("data"))) {
    db.put("hello".getBytes(UTF_8), "world".getBytes(UTF_8));
    Optional<byte[]> value = db.get("hello".getBytes(UTF_8));
}
```

</div>

المفاتيح سلاسل بايتية غير فارغة. تُنسخ المدخلات والمخرجات. تُرفض نطاقات
المسح الفارغة والحدود السالبة. أغلق اللقطات وعمليات المسح والمخزن، ولا تشارك
مخزنًا واحدًا بين عمليات مختلفة.

## الاستخدام

### واجهة سطر الأوامر

الصيغة العامة:

<div dir="ltr" align="left">

```text
usage: geode DIRECTORY put KEY VALUE | get KEY | delete KEY | scan FROM TO | compact
```

</div>

| الأمر | السلوك | ملاحظات |
|---|---|---|
| `put KEY VALUE` | يخزّن القيمة تحت المفتاح | يُرمَّز المفتاح والقيمة بـ UTF-8 من الوسيط |
| `get KEY` | يطبع القيمة كنص UTF-8 | يخرج بالرمز `3` إذا لم يوجد المفتاح |
| `delete KEY` | يحذف المفتاح | الحذف غير الموجود ليس خطأً |
| `scan FROM TO` | يطبع حتى 1000 مدخلة بالست عشري | من `FROM` شاملًا إلى `TO` غير شامل |
| `compact` | يضغط الحالة الحيّة إلى مقطع جديد | يستهلك مساحة قرص إضافية للأجيال القديمة |

كل أمر يفتح المخزن ثم يغلقه. لا تُمرَّر الوسائط إلى صدفة، لذا لا يوجد تفسير
للرموز الخاصة. عند الخطأ تُطبع رسالة على `stderr` بالصيغة `geode: ...`
ويخرج البرنامج بالرمز `1`.

### واجهة المكتبة

<div dir="ltr" align="left">

```java
import static java.nio.charset.StandardCharsets.UTF_8;
import static java.util.List.of;

import dev.sifr.geode.*;
import java.nio.file.Path;

GeodeOptions options = GeodeOptions.builder(Path.of("data"))
        .durability(GeodeOptions.Durability.SYNC)
        .maxLiveBytes(64L * 1024 * 1024)
        .build();

try (Geode db = Geode.open(options)) {
    db.put("a".getBytes(UTF_8), "1".getBytes(UTF_8));
    db.write(of(
            Mutation.put("b".getBytes(UTF_8), "2".getBytes(UTF_8)),
            Mutation.delete("a".getBytes(UTF_8))));

    try (Snapshot snapshot = db.snapshot();
         Scan scan = snapshot.scan("a".getBytes(UTF_8), "z".getBytes(UTF_8), 10)) {
        while (scan.next()) {
            Entry entry = scan.entry();
            // entry.key() and entry.value() return detached copies
        }
    }
}
```

</div>

استخدم `write(Iterable<Mutation>)` لدفعة ذرّية واحدة. ترتيب التكرار يحدد
ترتيب التطبيق داخل الدفعة، والدفعة كلها إطار WAL واحد: إما أن تُطبَّق كاملة
أو لا تُطبَّق. `put` و`delete` هما اختصاران لدفعة من عنصر واحد.

اللقطة (`Snapshot`) تمثل نقطة زمنية ثابتة: لا تؤثر التعديلات اللاحقة فيها،
ويجب إغلاقها. المسح (`Scan`) يقرأ حتى الحد الأعلى غير شاملًا، ويعيد مدخلات
منفصلة عن المخازن الداخلية؛ استخدم `close()` أو حلقة `for` مع try-with-resources.

## القدرات الحالية

- **WAL دفعي ذرّي بتأطير CRC-32.** الإطار الواحد يساوي دفعة واحدة؛ تُهمَل
  الذيول الممزّقة، بينما يبقى التلف داخل البيانات المكتوبة خطأً قاتلًا.
- **استعادة عند كل نقطة قطع لإلحاق، وبكلا شكلي التمزّق.** تعدّد الاختبارات كل
  إزاحة اقتطاع بدلًا من أخذ عيّنة واحدة.
- **كاتب واحد وقرّاء متزامنون.** تُنشر الحالة المرتّبة غير القابلة للتغيير
  للقرّاء، ولا تستطيع عملية ثانية الاستيلاء على عقدة المخزن.
- **لقطات ثابتة ونتائج مسح منفصلة.** لا تكشف القراءات مخازن داخلية قابلة
  لإعادة الاستخدام، وتُنسخ المدخلات.
- **ضغط صريح إلى مقطع مرتّب محمي باختبار جمع (checksum).** يختار تبديل
  البيان (manifest) جيلًا واحدًا متسقًا ويبقى صالحًا بعد إعادة الفتح.
- **معالجة آمنة للانهيار في البيان والأجيال.** يُرفض مقطع من جيل آخر، ويُحرَّر
  العقد عند فشل الفتح.
- **فحص نموذجي حتمي مقابل خريطة مرجعية.** جولة عشوائية من 1,500 خطوة تقارن
  كل عملية يمكن ملاحظتها.
- **واجهة سطر أوامر:** `put` و`get` و`delete` و`scan` و`compact`.

## التحقق والاختبارات

شغّلت على عتاد القياس (OpenJDK 25.0.5.1 و27.0.1.1 مع Maven 3.10.0 على Linux
x86-64):

<div dir="ltr" align="left">

```sh
mvn --batch-mode clean verify
```

</div>

النتيجة على كلا الإصدارين: `BUILD SUCCESS`، و21 اختبارًا، و0 فشل، و0 خطأ،
و0 متخطى (3 تنسيق، 1 نموذج عشوائي، 12 محرك، 5 حقن أعطال WAL). كما يبني
البناء متعدد الوحدات وحدة قياس JMH.

سلسلة الدخان لواجهة سطر الأوامر نُفّذت على `core/target/geode-*.jar`:
`put greeting hello`، ثم طبع `get greeting` القيمة `hello`، وطبع `scan a z`
السطر `6772656574696e67 68656c6c6f`، وحفظ `compact` المدخلة وبقيت
`get greeting` تعيد `hello`.

الفحوص الآلية تغطي: ترميز الإطارات والمقاطع، رفض التلف، كل إزاحة اقتطاع
بكلا شكلي التمزّق، ذرّية الدفعة، ثبات اللقطة وملكية المصفوفات، تزامن
القرّاء، عقدة العملية، الجيل غير المثبَّت، حدود الوسائط، والنموذج الحتمي.
وخريطة كل بند مقابل شيفرته واختباره في [docs/VERIFICATION.md](docs/VERIFICATION.md)
(بالإنجليزية)، والتفاصيل الهندسية في [docs/ar/ENGINEERING.md](docs/ar/ENGINEERING.md).

## البنية والتنفيذ

<div dir="ltr" align="left">

```text
core/src/main/java/dev/sifr/geode
  Geode.java             public store interface
  GeodeOptions.java      directory, durability, size and verification options
  GeodeEngine.java       lease, WAL append, state publication, compaction