<div dir="rtl" align="right">

# التحقق

[English](../VERIFICATION.md) | **العربية**

## التشغيل

من جذر المستودع، مع JDK 25 أو أحدث وMaven 3.10 أو أحدث:

<div dir="ltr" align="left">

```sh
mvn -q clean verify
```

</div>

على هذا الجهاز (OpenJDK 25.0.5.1 و27.0.1.1، Maven 3.10.0، Linux x86-64،
XFS) يُبلّغ كلا الإصدارين عن `BUILD SUCCESS` مع 23 اختبارًا، و0 فشل، و0 خطأ،
و0 متخطى:

| صنف الاختبار | الاختبارات | الزمن (JDK 27) |
|---|---:|---:|
| `FormatTest` | 3 | 0.09 ث |
| `GeodeEngineTest` | 14 | 2.06 ث |
| `RandomizedModelTest` | 1 | 1.80 ث |
| `WalRecoveryFaultTest` | 5 | 1.81 ث |

`mvn -q clean verify` يبني المكتبة وحدها. تُبنى حزمة القياس بـ
`mvn -q -Pbenchmarks clean verify`.

## ما يثبته كل صنف

### `FormatTest`

| الاختبار | ما يثبته |
|---|---|
| `logRoundTripsBinaryMutations` | المفاتيح البايتية التي تحوي صفرًا و`0xFF` تنجو من التأطير والإعادة، والوضع والحذف يعودان كما هما |
| `segmentUsesDocumentedLittleEndianEncoding` | رأس المقطع وأطوال المدخلات تطابق التخطيط الصغير النهاية الموثّق بايتًا ببايت |
| `segmentRejectsCorruption` | بايت مقلوب في مقطع مثبَّت يفشل اختبار الجمع |

### `GeodeEngineTest`

| الاختبار | ما يثبته |
|---|---|
| `persistsOrderedEntriesAndDeletes` | الترتيب معجمي غير موقّع، والحذف يبقى، والبيانات تنجو من الإغلاق وإعادة الفتح |
| `snapshotIsStableAndInputsAreOwned` | اللقطة لا تتغيّر بالكتابة اللاحقة، ومصفوفات المستدعي تُنسخ، واللقطة المغلقة ترفض القراءة |
| `compactionPreservesDataAcrossReopen` | الضغط يحفظ المدخلات المئة ويقبل المخزن الكتابة بعده |
| `truncatedTailDoesNotLosePreviousFrames` | قطع الإطار الأخير يبقي الدفعات السابقة |
| `everyTruncatedTailOffsetRecoversOnlyCompleteBatches` | كل إزاحة اقتطاع في سجل من دفعتين تستعيد الدفعات الكاملة فقط، وكل مخزن مستعاد يقبل كتابة جديدة ويحفظها |
| `atomicBatchSurvivesTruncationWithoutPartialVisibility` | الدفعة المقتطعة ذات التعديلين لا تُظهر أيًا منهما |
| `uncommittedGenerationCannotReplaceCommittedManifest` | ملفات جيل لا يسمّيه البيان تُهمَل |
| `manifestRejectsSegmentFromAnotherGeneration` | مقطع لا تطابق بصمته البيان يفشل الفتح |
| `failedOpenReleasesStoreLease` | الفتح الفاشل يحرّر العقدة، فيُفتح المجلد المصحَّح بعده |
| `secondProcessCannotAcquireStoreLease` | الفتح الثاني للمجلد نفسه يفشل ما دام الأول يملك العقدة |
| `concurrentReadersObserveCompleteValues` | أربعة خيوط قراءة ترى قيمًا كاملة أثناء 100 كتابة |
| `rejectsInvalidLimitsAndOperations` | المفاتيح الفارغة ونطاقات المسح المقلوبة والقيم الفارغة تُرفض |
| `rejectedBatchLeavesTheStoreUnchanged` | الدفعة التي تحوي تعديلًا غير صالح لا تطبّق أيًا من تعديلاتها الصالحة، ويبقى المخزن قابلًا للكتابة |
| `liveByteLimitRejectsTheBatchAndKeepsTheStoreUsable` | الدفعة التي تتجاوز `maxLiveBytes` تُرفض، والحالة الحيّة لا تتغيّر، والحذف ثم الكتابة الجديدة ينجحان |

### `RandomizedModelTest`

`deterministicOperationModelMatchesReferenceMap` ينفّذ 1,500 عملية حتمية (وضع،
حذف، دفعة من خمسة تعديلات، ضغط) مقابل `TreeMap` مرجعية، ويقارن كل مفتاح حيّ
وكل نتيجة مسح والحالة بعد إعادة فتح جديدة.

### `WalRecoveryFaultTest`

| الاختبار | ما يثبته |
|---|---|
| `everyTornAppendOverZeroTailReopensWithPriorBatchIntact` | كل نقطة قطع لإلحاق مكتوبة فوق الذيل الصفري تُسقط الدفعة المتوقفة وحدها، وتنجو الدفعة السابقة ويقبل المخزن كتابة جديدة |
| `tornLengthFieldRecoversWhenOnlyFillerFollows` | رأس إطار نصف مكتوب يتبعه حشو يُعامل كإلحاق متوقف |
| `corruptedDurableFrameStaysFatal` | جمع تالف داخل بيانات مكتوبة يفشل الفتح بدل فقد دفعة مقرّة |
| `corruptedDurablePayloadStaysFatal` | بايت تالف في الحمولة داخل بيانات مكتوبة يفشل الفتح |
| `interruptedBatchIsAtomicUnderBothTearShapes` | القطع والتمزّق فوق الحشو يتفقان: تعديلا الدفعة يظهران معًا أو لا يظهران |

اختبارا نقاط القطع يعدّدان كل إزاحة بايت، لا عيّنة. حجم السجل في تلك الاختبارات
1 MiB لكل مخزن مرشح، ولهذا تكتب المجموعة مئات الميغابايت من البيانات المؤقتة،
ولهذا يوضع مجلد العمل تحت `core/target/test-tmp` بدل مجلد النظام المؤقت.

## اختبار سطر الأوامر

نُفّذ على `core/target/geode-0.1.0.jar`:

<div dir="ltr" align="left">

```sh
java -jar core/target/geode-0.1.0.jar ./data put greeting hello
java -jar core/target/geode-0.1.0.jar ./data get greeting
java -jar core/target/geode-0.1.0.jar ./data scan a z
java -jar core/target/geode-0.1.0.jar ./data compact
java -jar core/target/geode-0.1.0.jar ./data get greeting
```

</div>

الخرج:

<div dir="ltr" align="left">

```text
hello
6772656574696e67 68656c6c6f
hello
```

</div>

يطبع `scan a z` المفتاح `greeting` والقيمة `hello` بالتمثيل السداسي، ويحفظ
`compact` كليهما.

## اختبار الانهيار

`RecoveryRunner` يبدأ عملية جافا فرعية، وينتظر 200 كتابة `SYNC` مقرّة فوق 5,000
مدخلة موجودة، ويقتلها بـ `SIGKILL`، ثم يعيد فتح المخزن ويقرأ كل مفتاح. الأسطر
الأخيرة من خرجه:

<div dir="ltr" align="left">

```json
{"workload":"reopen_verify","entries":20000,"elapsed_ms":94.350,"per_entry_us":4.717}
{"workload":"crash_recovery","pre_existing":5000,"acked":200,"lost_acknowledged":0,"recovery_ms":42.710}
{"bytes_on_disk":4591048}
```

</div>

الاختبار يؤكّد ولا يطبع فقط: مفتاح موجود مفقود أو كتابة مقرّة مفقودة تفشل
التشغيل.

<div dir="ltr" align="left">

```sh
WORK=/home/sifr/Workspaces/negative-build/geode-bench
mvn -q -Pbenchmarks -DskipTests package
java -cp benchmarks/target/geode-benchmarks-0.1.0.jar dev.sifr.geode.WorkloadRunner \
  geode fill $WORK/crash 5000 SYNC
java -cp benchmarks/target/geode-benchmarks-0.1.0.jar dev.sifr.geode.RecoveryRunner \
  crash $WORK/crash 5000 200
```

</div>

## ما لا يغطيه

- **انقطاع الكهرباء.** اختبار الانهيار يرسل `SIGKILL`، وهو يزيل العملية لا مخزن
  الصفحات. سلوك مخزن الجهاز عند انقطاع حقيقي خارج ما يستطيع اختبار جافا
  ممارسته.
- **مصفوفة أنظمة الملفات.** كل الاختبارات والقياسات على XFS. إعادة التسمية
  الذرّية ودفع المجلد مفحوصان بالسلوك، لا على كل نظام ملفات.
- **حقن أخطاء الإدخال والإخراج.** لا توجد نقطة حقن تفشّل `write` أو `force` أو
  `rename` عند خطوة مختارة، فمسارات حالة الفشل تُبلغ بأخطاء عادية واختبارات
  الإلحاق المقطوع.
- **تنازع العمليات.** اختبار العقدة يأخذ قفلًا ثانيًا في العملية نفسها، وهو ينتج
  تعارض `FileLock` نفسه الذي تنتجه عملية أخرى. المجموعة الآلية لا تبدأ عملية
  منافسة.
- **ترحيل التنسيق.** الإصدار 1 هو التنسيق الوحيد، فلا شيء لترحيله ولا نموذج
  ذهبي من إصدار أقدم.

</div>
