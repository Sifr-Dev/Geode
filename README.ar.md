<div dir="rtl" align="right">

# Geode

**مخزن مفتاح/قيمة مرتّب على البايتات، قابل للاستعادة بعد الانهيار، لجافا 25 وما بعده.**

<img src="assets/negative-mark.svg" alt="Negative" width="64" height="64">

[English](README.md) | **العربية**

## نظرة عامة

Geode محرك تخزين مضمَّن يعمل داخل عملية جافا واحدة، ويخزّن مفاتيح بايتية غير
فارغة بترتيب معجمي. يجمع المحرك سجل كتابة مسبقة (WAL) دفعيًا وذرّيًا، وحالة
مرتّبة غير قابلة للتغيير تُنشر للقرّاء، ولقطات ثابتة، وعمليات مسح محدودة
البُعد، وضغطًا صريحًا، خلف واجهة جافا صغيرة. هو أساس متانة بإصدار `0.x`
لتجارب التخزين، وليس قاعدة بيانات SQL عامة.

أسماء المنتج والمستودع: الاسم البرمجي **Geode**، والمستودع
`Sifr-Dev/Geode`. مسار الحزمة `dev.sifr.geode`، ومعرّف قطعة Maven هو
`dev.sifr:geode`، واسم ملف الجار `geode-0.1.0.jar`.

## القدرات الحالية

- **WAL دفعي ذرّي بتأطير CRC-32.** الإطار الواحد يساوي دفعة واحدة؛ تُهمَل
  الذيول الممزّقة، بينما يبقى التلف داخل البيانات المكتوبة خطأً قاتلًا.
  الإثبات: `core/src/main/java/dev/sifr/geode/Format.java`،
  `FormatTest.logRoundTripsBinaryMutations`،
  `FormatTest.segmentRejectsCorruption`.
- **استعادة عند كل نقطة قطع لإلحاق، وبكلا شكلي التمزّق.** تعدّد الاختبارات كل
  إزاحة اقتطاع بدلًا من أخذ عيّنة واحدة.
  الإثبات: `WalRecoveryFaultTest.everyTornAppendOverZeroTailReopensWithPriorBatchIntact`،
  `WalRecoveryFaultTest.interruptedBatchIsAtomicUnderBothTearShapes`.
- **كاتب واحد وقرّاء متزامنون.** تُنشر الحالة المرتّبة غير القابلة للتغيير
  للقرّاء، ولا تستطيع عملية ثانية الاستيلاء على عقدة المخزن.
  الإثبات: `GeodeEngineTest.concurrentReadersObserveCompleteValues`،
  `GeodeEngineTest.secondProcessCannotAcquireStoreLease`.
- **لقطات ثابتة ونتائج مسح منفصلة.** لا تكشف القراءات مخازن داخلية قابلة
  لإعادة الاستخدام، وتُنسخ المدخلات.
  الإثبات: `GeodeEngineTest.snapshotIsStableAndInputsAreOwned`.
- **ضغط صريح إلى مقطع مرتّب محمي باختبار جمع (checksum).** يختار تبديل
  البيان (manifest) جيلًا واحدًا متسقًا ويبقى صالحًا بعد إعادة الفتح.
  الإثبات: `GeodeEngineTest.compactionPreservesDataAcrossReopen`،
  `GeodeEngineTest.uncommittedGenerationCannotReplaceCommittedManifest`.
- **معالجة آمنة للانهيار في البيان والأجيال.** يُرفض مقطع من جيل آخر، ويُحرَّر
  العقد عند فشل الفتح.
  الإثبات: `GeodeEngineTest.manifestRejectsSegmentFromAnotherGeneration`،
  `GeodeEngineTest.failedOpenReleasesStoreLease`.
- **فحص نموذجي حتمي مقابل خريطة مرجعية.** جولة عشوائية من 1,500 خطوة تقارن
  كل عملية يمكن ملاحظتها.
  الإثبات: `RandomizedModelTest.deterministicOperationModelMatchesReferenceMap`.
- **واجهة سطر أوامر:** `put` و`get` و`delete` و`scan` و`compact`.
  الإثبات: `core/src/main/java/dev/sifr/geode/cli/Main.java`.

## التثبيت والتهيئة

المتطلبات: JDK 25 أو أحدث، وMaven 3.10 أو أحدث.

<div dir="ltr" align="left">

```sh
git clone https://github.com/Sifr-Dev/Geode.git
cd Geode
JAVA_HOME=/usr/lib/jvm/java-25-openjdk mvn clean verify
```

</div>

يُنتج البناء ملفين قابلين للتشغيل: `core/target/geode-0.1.0.jar` (المكتبة
وواجهة سطر الأوامر) و`benchmarks/target/geode-benchmarks-0.1.0.jar` (حزمة
قياس JMH مظلَّلة). لا يوجد تثبيت نظامي ولا سكربت تثبيت؛ استخدم الجار مباشرة
أو أضف وحدة `geode` كاعتماد في مشروعك.

لا تُشغّل البناء بأكثر من إصدار JDK في وقت واحد داخل نفس الشجرة؛ حدّد
`JAVA_HOME` صريحًا لكل بناء. الإصدار المستهدف في POM هو 25 (`maven.compiler.release`)،
والمصفوفة المختبَرة في CI هي 25 و27 على Temurin.

## البدء السريع

<div dir="ltr" align="left">

```sh
java -jar core/target/geode-0.1.0.jar /tmp/geode-data put greeting hello
java -jar core/target/geode-0.1.0.jar /tmp/geode-data get greeting   # hello
java -jar core/target/geode-0.1.0.jar /tmp/geode-data scan a z       # hex entries
java -jar core/target/geode-0.1.0.jar /tmp/geode-data compact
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

## البنية والتنفيذ

<div dir="ltr" align="left">

```text
core/src/main/java/dev/sifr/geode
  Geode.java             public store interface
  GeodeOptions.java      directory, durability, size and verification options
  GeodeEngine.java       lease, WAL append, state publication, compaction
  Format.java            WAL frame and sorted-segment encoding, CRC-32
  StorageState.java      immutable ordered state and manifest/generation files
  Snapshot.java          point-in-time read view
  Scan.java / StateScan.java  bounded lexicographic iteration
  Entry.java / Mutation.java  value and batch records
  cli/Main.java          put/get/delete/scan/compact entry point
benchmarks               JMH harness (no comparative claim yet)
docs/FORMAT.md           byte-level storage format, version 1
```

</div>

### نموذج التزامن

- كاتب واحد متسلسل: كل `put`/`delete`/`write`/`compact` يأخذ قفل الكاتب.
- القراءة النقطية `get` تأخذ قفل الكاتب أيضًا، ثم تعيد نسخة منفصلة من القيمة.
- اللقطة أو المسح ينشر مرجعًا إلى الحالة الحالية ويضع علامة `shared`. عند أول
  تعديل لاحق تُنسخ الخريطة مرة واحدة ثم تُعدَّل في مكانها حتى تُنشر حالة جديدة.
  لذلك تكلفة الفتح المتكرر للمسح بلا كتابة بينها ثابتة تقريبًا، بينما لا تدفع
  مراحل الكتابة الكثيفة تكلفة نسخ في كل تعديل.
- عملية واحدة فقط تملك المخزن: يُحجز ملف `LOCK` بقفل نظام الملفات طوال عمر
  المخزن. العملية الثانية تحصل على خطأ `database is already opened by another
  process`، والفتح المتداخل في العملية نفسها يعطي
  `database is already opened in this process`.

### دورة الفتح والاستعادة

1. تُنشأ الأدلة إن لم تكن موجودة، ويُفتح `LOCK` ويُقفل حصريًا.
2. يُقرأ `MANIFEST` إن وُجد، فيحدد الجيل `G` والملفين `segment-G.sst`
   و`wal-G.log`.
3. يُقرأ المقطع ويتحقق CRC-32 الخاص به، ويُقارن ببصمة المقطع المسجلة في
   البيان؛ أي اختلاف يفشل الفتح.
4. تُطبَّق إطارات WAL المكتملة بالترتيب فوق الحالة المستعادة، وتُتحقق حدود
   المفاتيح والقيم.
5. تُحفظ الحالة المستعادة دائمًا في نقطة تحقق جديدة: مقطع جديد، وبيان جديد،
   وسجل WAL جديد مسبق التخصيص. لذلك لا يُلحق أبدًا بعد ذيل تالف، ولا يُعاد
   تطبيق سجل سبق حفظه.

### التخزين على القرص

| الملف | الدور |
|---|---|
| `LOCK` | عقدة العملية الواحدة |
| `MANIFEST` | يختار الجيل المثبَّت وبصمة المقطع والتسلسل |
| `segment-G.sst` | حالة مرتّبة كاملة لجيل `G` |
| `wal-G.log` | إطارات الدفعات بعد نقطة التحقق للجيل `G` |
| `segment.tmp` / `wal.tmp` / `MANIFEST.tmp` | ملفات مؤقتة تُستبدل ذريًا |

تفاصيل الترميز البايتي في [docs/FORMAT.md](docs/FORMAT.md) ونسخته العربية
[docs/ar/FORMAT.md](docs/ar/FORMAT.md).

### الضغط

الضغط يكتب الحالة الحيّة كاملة إلى مقطع مرتّب جديد، ويكتب WAL جديدًا، ثم
يستبدل البيان استبدالًا ذريًا واحدًا. المقطع والسجل يُكتبان ويُدفعان إلى القرص
تحت أسماء مؤقتة قبل تبديل البيان ومزامنة الدليل، لذا يختار تبديل واحد جيلًا
متسقًا. يُشغَّل الضغط صراحةً عبر `compact()` أو تلقائيًا بعد كتابة تتجاوز فيها
نهاية السجل `maxSegmentBytes`. تُحتفظ ملفات الأجيال القديمة للتشخيص في هذه
المرحلة، لذا يزداد استهلاك القرص مع الضغط المتكرر حتى توجد سياسة استرجاع.

## الإعدادات ومرجع الواجهة

### `GeodeOptions`

سجل ثابت (record) لا تتأثر دلالات التخزين فيه بخصائص النظام. أنشئه عبر
`GeodeOptions.builder(Path)`.

| الحقل | الافتراضي | المعنى |
|---|---|---|
| `directory` | — | دليل المخزن، يُطبَّع إلى مسار مطلق |
| `durability` | `SYNC` | `SYNC` يفرض كل دفعة، و`FLUSH_ONLY` يكتفي بمخزن نظام الملفات |
| `maxLiveBytes` | 16 MiB | سقف مجموع بايتات المفاتيح والقيم الحيّة |
| `maxSegmentBytes` | 64 MiB | عتبة الضغط التلقائي ونهاية السجل |
| `maxKeyBytes` | 4096 | أقصى طول مفتاح |
| `maxValueBytes` | 4 MiB | أقصى طول قيمة |
| `verifyOnOpen` | `true` | حقل محفوظ؛ لا يوجد في هذا الإصدار مسار يقرأه، والتحقق من CRC-32 يتم دائمًا |

قيود البناء: `maxLiveBytes >= maxKeyBytes + maxValueBytes`، و`maxSegmentBytes >= 1024`،
و`maxKeyBytes >= 1`، و`maxValueBytes >= 1`، وإلا يُرفض البناء بـ
`IllegalArgumentException`.

### أعضاء `Geode`

| العضو | يعيد | ملاحظات |
|---|---|---|
| `static open(Path)` | `Geode` | خيارات افتراضية |
| `static open(GeodeOptions)` | `Geode` | تحقق كامل من الحدود |
| `get(byte[] key)` | `Optional<byte[]>` | نسخة منفصلة، أو `Optional.empty()` |
| `put(byte[] key, byte[] value)` | `void` | دفعة من عنصر واحد |
| `delete(byte[] key)` | `void` | حذف غير موجود ليس خطأً |
| `write(Iterable<Mutation>)` | `void` | دفعة ذرّية واحدة بترتيب التكرار |
| `snapshot()` | `Snapshot` | نقطة زمنية ثابتة، يجب إغلاقها |
| `scan(from, to, limit)` | `Scan` | من `from` شاملًا إلى `to` غير شامل، والحد غير سالب |
| `compact()` | `void` | ضغط صريح |
| `close()` | `void` | يدفع السجل إلى القرص ويحرّر العقدة؛ آمن للاستدعاء المتكرر |

### الأخطاء المتوقعة

| الحالة | النوع والرسالة |
|---|---|
| مفتاح فارغ | `IllegalArgumentException: keys must not be empty` |
| قيمة أكبر من الحد | `IllegalArgumentException: value exceeds configured byte limit` |
| مفتاح أكبر من الحد | `IllegalArgumentException: key exceeds configured byte limit` |
| دفعة حذف تحمل قيمة | `IllegalArgumentException: delete mutations cannot contain a value` |
| حد أعلى للمسح لا يسبق الأدنى | `IllegalArgumentException: scan lower bound must be less than upper bound` |
| حد مسح سالب | `IllegalArgumentException: scan limit must be non-negative` |
| تجاوز بايتات الحيّة | `IOException: live-byte limit reached; compacting cannot reclaim live values` |
| مخزن مغلق | `IOException: database is closed` للقراءة/الكتابة، و`IllegalStateException` للقطة أو مسح |
| عقدة محجوزة | `IOException: database is already opened by another process` |

## استكشاف الأخطاء

**`database is already opened by another process`**
عملية أخرى تملك `LOCK`. أغلق المخزن في العملية الأولى، أو تحقق من عمليات
جافا المعلّقة. لا تحذف ملف `LOCK` أثناء تشغيل عملية؛ القفل مرتبط بالقناة لا
بمحتوى الملف.

**`database is already opened in this process`**
فتحت الدليل نفسه مرتين في JVM واحد. استخدم مخزنًا واحدًا لكل دليل داخل
العملية، أو أغلق الأول قبل فتح الثاني.

**`segment identity does not match committed manifest`**
البيان والمقطع لا ينتميان إلى الجيل نفسه، غالبًا بسبب نسخ جزئي أو استبدال
يدوي. لا تُصلح الملفات بالتحرير اليدوي؛ استعد نسخة متسقة من الدليل أو
اترك المخزن يُفتح من نسخة احتياطية سليمة.

**`live-byte limit reached`**
الحالة الحيّة تتجاوز `maxLiveBytes`، والضغط لا يستطيع استرجاع قيم حيّة.
احذف مفاتيح، أو ارفع الحد، أو قسّم البيانات بين مخازن. لاحظ أن الفحص يحدث
بعد تطبيق الدفعة على الخريطة في الذاكرة وقبل إلحاقها بالسجل؛ بعد هذا الخطأ
أعد فتح المخزن قبل الاعتماد على الحالة، لأن الذاكرة قد تحمل تعديلًا غير مثبت.

**`atomic checkpoint replacement is required but unsupported`**
نظام الملفات لا يدعم النقل الذري داخل الدليل. استخدم نظام ملفات محليًا
يدعم الاستبدال الذري ومزامنة الدليل.

**`database entered failed state; reopen to recover`**
فشل إلحاق أو ضغط بعد تقدّم الخريطة في الذاكرة. المخزن يرفض القراءة
والكتابة بعد ذلك حتى يُعاد فتحه؛ الاستعادة من WAL تعيد الحالة المثبتة.

**قيمة تالفة أو مفتاح مفقود بعد إعادة التشغيل**
تحقق من أن العملية أُغلقت بـ`close()`، ومن أن وضع المتانة `SYNC` إن كنت
تحتاج نجاة من انقطاع الكهرباء. `FLUSH_ONLY` يقرّ بالكتابة في مخزن نظام
الملفات وقد يفقد تعديلات مقرّة عند انقطاع الطاقة.

**المسح لا يعيد شيئًا**
تأكد أن المفتاحين غير فارغين وأن الأدنى يسبق الأعلى بترتيب البايتات غير
الموقّعة، وأن المفاتيح المخزنة تقع بين `from` شاملًا و`to` غير شامل. الحد `0`
يعيد مسحًا فارغًا دون خطأ.

## التحقق والاختبارات

نُفّذ في 2025-01-06 باستخدام OpenJDK 25.0.5.1 و27.0.1.1 مع Maven 3.10.0 على
Linux x86-64:

<div dir="ltr" align="left">

```sh
JAVA_HOME=/usr/lib/jvm/java-25-openjdk mvn --batch-mode clean verify
```

</div>

النتيجة على كلا الإصدارين: `BUILD SUCCESS`، و21 اختبارًا، و0 فشل، و0 خطأ،
و0 متخطى (3 تنسيق، 1 نموذج عشوائي، 12 محرك، 5 حقن أعطال WAL). كما يبني
البناء متعدد الوحدات وحدة قياس JMH.

سلسلة الدخان لواجهة سطر الأوامر نُفّذت على `core/target/geode-0.1.0.jar`:
`put greeting hello`، ثم طبع `get greeting` القيمة `hello`، وطبع `scan a z`
السطر `6772656574696e67 68656c6c6f`، وحفظ `compact` المدخلة وبقيت
`get greeting` تعيد `hello`.

الفحوص الآلية تغطي: ترميز الإطارات والمقاطع، رفض التلف، كل إزاحة اقتطاع
بكلا شكلي التمزّق، ذرّية الدفعة، ثبات اللقطة وملكية المصفوفات، تزامن
القرّاء، عقدة العملية، الجيل غير المثبَّت، حدود الوسائط، والنموذج الحتمي.
التفاصيل في [docs/ENGINEERING.md](docs/ENGINEERING.md) و
[docs/ar/ENGINEERING.md](docs/ar/ENGINEERING.md).

## القياسات

لا يُنشر قياس مقارن. وحدة JMH تعمل، لكن أي ادعاء صالح يحتاج إلى تسجيل
JDK وGC وحجم الكومة ونظام الملفات ووضع المتانة وحجم البيانات وحالة الذاكرة
المخبأة. لا يجوز خلط زمن البحث في الذاكرة بزمن الكتابة الدائمة. نتائج
المصفوفة التجريبية السابقة موثقة في سجل الهندسة مع ظروفها، وليست ادعاءً
عامًا للأداء.

## القيود

- هذه المرحلة تستخدم خريطة مرتّبة كاملة وضغطًا للحالة الكاملة، وليست LSM
  متعددة المستويات أو نظام معاملات MVCC أو ذاكرة كتل مخبأة.
- CRC-32 يكشف التلف العارض ولا يوثّق سلامة الملفات ضد خصم يملك وصولًا كتابيًا.
- يُهمَل إطار WAL الأخير الجزئي؛ البيانات الداخلية المشوّهة قاتلة.
- الاستبدال الذري ودعم مزامنة الدليل مطلوبان، ودلالات الانهيار تعتمد مع ذلك
  على نظام الملفات والجهاز.
- تُحتفظ ملفات الأجيال القديمة للتشخيص، لذا يزيد استهلاك القرص مع الضغط
  المتكرر حتى توجد سياسة استرجاع.
- `FLUSH_ONLY` يقرّ الكتابات المخزّنة في نظام التشغيل وقد يفقد تعديلات مقرّة
  عند انقطاع الطاقة؛ `SYNC` يفرض كل دفعة.

## خارطة الطريق (غير منفّذة)

- تخزين LSM متعدد المستويات مع ذاكرة كتل مخبأة.
- معاملات MVCC وتنسيق بين عدة كتّاب.
- ترحيل تلقائي للتنسيق.
- استرجاع المقاطع وجدولة الضغط.
- تخزين موثَّق وأدلة على العبث.
- قياسات مقارنة مع SQLite وRocksDB بمنهجية موثقة.

## الترخيص

MIT؛ انظر [LICENSE](LICENSE).

## روابط

- النسخة الإنجليزية: [README.md](README.md)
- تنسيق التخزين: [docs/FORMAT.md](docs/FORMAT.md) — [العربية](docs/ar/FORMAT.md)
- سجل الهندسة: [docs/ENGINEERING.md](docs/ENGINEERING.md) — [العربية](docs/ar/ENGINEERING.md)
- قرار التصميم: [docs/decisions/0001-storage-model.md](docs/decisions/0001-storage-model.md)
  — [العربية](docs/ar/decisions/0001-storage-model.md)
- المساهمة: [CONTRIBUTING.md](CONTRIBUTING.md)
- الأمان: [SECURITY.md](SECURITY.md)

</div>
