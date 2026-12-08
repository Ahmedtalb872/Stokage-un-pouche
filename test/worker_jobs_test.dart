import 'package:flutter_test/flutter_test.dart';
import 'package:alfakhama/data/storage.dart';
import 'package:alfakhama/models/models.dart';
import 'package:alfakhama/models/plot.dart';
import 'package:alfakhama/pdf/invoice_strings.dart';
import 'package:alfakhama/pdf/job_invoice_pdf.dart';
import 'package:alfakhama/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppState s;
  final d = DateTime(2026, 10, 1);

  setUp(() async {
    s = AppState(MemoryStorage());
    await s.load();
    for (final w in [...s.workers]) {
      await s.deleteWorker(w.id);
    }
    await s.savePlot(
      Plot(
        id: 'p',
        name: 'منزل تفرغ زينة',
        location: 'تفرغ زينة',
        area: 300,
        purchaseDate: d,
        purchasePrice: 1000000,
        costs: const [],
        status: PlotStatus.building,
      ),
    );
    await s.saveWorker(
      Worker(
        id: 'w',
        name: 'الشيخ',
        monthlySalary: 0,
        hiredAt: d,
        contract: true,
      ),
    );
  });

  Worker worker() => s.workers.firstWhere((w) => w.id == 'w');

  test('a contract job is paid stage by stage until the amount ends', () async {
    final job = WorkJob(
      id: 'j',
      title: 'بناء منزل',
      agreed: 500000,
      start: d,
      place: 'plot',
      refId: 'p',
    );
    await s.saveJob('w', job);
    expect(Worker.fromJson(worker().toJson()).jobs.single.agreed, 500000);
    expect(s.monthlyPayroll, 0);

    await s.payJobStage(
      worker(),
      job,
      stage: 'الأساس',
      amount: 200000,
      date: d,
    );
    await s.payJobStage(
      worker(),
      job,
      stage: 'الجدران',
      amount: 150000,
      date: d.add(const Duration(days: 20)),
    );
    expect(s.jobPaid('j'), 350000);
    expect(s.jobLeft(job), 150000);
    expect(s.workerJobsLeft(worker()), 150000);
    // يُضاف لتكاليف القطعة، ويظهر في مصاريف العامل.
    expect(s.plotById('p')!.costsTotal, 350000);
    expect(s.paidToWorker('w'), 350000);

    // لا يُدفع أكثر من الباقي، ولا يقل المتفق عليه عن المدفوع.
    expect(
      () => s.payJobStage(worker(), job, stage: 'x', amount: 200000, date: d),
      throwsStateError,
    );
    expect(
      () => s.saveJob(
        'w',
        WorkJob(id: 'j', title: 'بناء منزل', agreed: 100, start: d),
      ),
      throwsStateError,
    );
    expect(() => s.deleteJob('w', 'j'), throwsStateError);

    // حذف مرحلة يزيلها من تكاليف القطعة أيضاً.
    await s.deleteJobStage(job, s.jobPayments('j').last.id);
    expect(s.jobPaid('j'), 200000);
    expect(s.plotById('p')!.costsTotal, 200000);

    for (final l in InvoiceLanguage.values) {
      final pdf = await buildJobInvoicePdf(
        worker: worker(),
        job: job,
        company: s.company,
        stages: [(date: d, stage: 'الأساس', amount: 200000)],
        language: l,
      );
      expect(pdf.length, greaterThan(1000));
    }
  });
}
