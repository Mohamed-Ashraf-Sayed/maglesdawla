// Demo data seeder — idempotent (safe to re-run; skips records that exist).
// Run inside the api container: node prisma/seed-demo.js
const bcrypt = require('bcryptjs');
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const DEMO_PASSWORD = 'Demo@12345';

const members = [
  {
    nationalId: '28503151201234',
    fullNameAr: 'أحمد محمود عبد الحليم السيد',
    fullNameEn: 'أحمد محمود',
    judicialRank: 'مستشار',
    currentCourt: 'محكمة القضاء الإداري ببني سويف',
    mobile: '01001234567',
    whatsapp: '01001234567',
    governorate: 'بني سويف',
    specialization: 'قضاء إداري',
    currentPosition: 'رئيس دائرة',
    workPlace: 'محكمة القضاء الإداري ببني سويف',
    accountingUnit: null,
    address: 'بني سويف — شارع عبد السلام عارف',
    birthDate: new Date('1985-03-15'),
    appointmentDate: new Date('2010-09-01'),
  },
  {
    nationalId: '28811223304455',
    fullNameAr: 'محمد إبراهيم حسن الجندي',
    fullNameEn: 'محمد الجندي',
    judicialRank: 'مستشار مساعد (أ)',
    currentCourt: 'هيئة مفوضي الدولة',
    mobile: '01112345678',
    whatsapp: '01112345678',
    governorate: 'القاهرة',
    specialization: 'فتوى وتشريع',
    currentPosition: 'مفوض دولة',
    workPlace: 'هيئة مفوضي الدولة — القاهرة',
    accountingUnit: 'انتداب — وزارة العدل',
    address: 'القاهرة — مدينة نصر',
    birthDate: new Date('1988-11-22'),
    appointmentDate: new Date('2013-10-01'),
  },
  {
    nationalId: '29005064412233',
    fullNameAr: 'مصطفى كامل عبد العزيز النجار',
    fullNameEn: 'مصطفى النجار',
    judicialRank: 'نائب',
    currentCourt: 'محكمة القضاء الإداري بالقاهرة',
    mobile: '01223456789',
    whatsapp: '01223456789',
    governorate: 'الجيزة',
    specialization: 'قضاء إداري',
    currentPosition: 'عضو يسار',
    workPlace: 'محكمة القضاء الإداري بالقاهرة',
    accountingUnit: null,
    address: 'الجيزة — الدقي',
    birthDate: new Date('1990-05-06'),
    appointmentDate: new Date('2015-09-15'),
  },
  {
    nationalId: '27909301505678',
    fullNameAr: 'خالد سعيد محمد الشريف',
    fullNameEn: 'خالد الشريف',
    judicialRank: 'وكيل مجلس الدولة',
    currentCourt: 'المحكمة الإدارية العليا',
    mobile: '01005556677',
    whatsapp: '01005556677',
    governorate: 'القاهرة',
    specialization: 'إدارية عليا',
    currentPosition: 'نائب رئيس دائرة',
    workPlace: 'المحكمة الإدارية العليا',
    accountingUnit: null,
    address: 'القاهرة — مصر الجديدة',
    birthDate: new Date('1979-09-30'),
    appointmentDate: new Date('2004-10-01'),
  },
  {
    nationalId: '29207181812345',
    fullNameAr: 'عمر فاروق أحمد عبد الرحمن',
    fullNameEn: 'عمر فاروق',
    judicialRank: 'مفوض',
    currentCourt: 'المحكمة التأديبية ببني سويف',
    mobile: '01198765432',
    whatsapp: '01198765432',
    governorate: 'بني سويف',
    specialization: 'تأديبي',
    currentPosition: 'مفوض',
    workPlace: 'المحكمة التأديبية ببني سويف',
    accountingUnit: 'انتداب — محافظة بني سويف',
    address: 'بني سويف — الواسطى',
    birthDate: new Date('1992-07-18'),
    appointmentDate: new Date('2017-10-01'),
  },
  {
    nationalId: '29410052623456',
    fullNameAr: 'ياسر علي محمود درويش',
    fullNameEn: 'ياسر درويش',
    judicialRank: 'مندوب',
    currentCourt: 'محكمة القضاء الإداري بالفيوم',
    mobile: '01287654321',
    whatsapp: '01287654321',
    governorate: 'الفيوم',
    specialization: 'قضاء إداري',
    currentPosition: 'مندوب',
    workPlace: 'محكمة القضاء الإداري بالفيوم',
    accountingUnit: null,
    address: 'الفيوم — حي الجامعة',
    birthDate: new Date('1994-10-05'),
    appointmentDate: new Date('2019-10-01'),
  },
  {
    nationalId: '28306280909876',
    fullNameAr: 'هشام عبد الفتاح السيد عامر',
    fullNameEn: 'هشام عامر',
    judicialRank: 'مستشار',
    currentCourt: 'قسم الفتوى والتشريع',
    mobile: '01009871234',
    whatsapp: '01009871234',
    governorate: 'القاهرة',
    specialization: 'فتوى وتشريع',
    currentPosition: 'عضو قسم الفتوى',
    workPlace: 'قسم الفتوى والتشريع',
    accountingUnit: 'انتداب — وزارة التعليم العالي',
    address: 'القاهرة — المعادي',
    birthDate: new Date('1983-06-28'),
    appointmentDate: new Date('2008-09-01'),
  },
  {
    nationalId: '28704122210987',
    fullNameAr: 'طارق رمضان عبد الله غنيم',
    fullNameEn: 'طارق غنيم',
    judicialRank: 'مستشار مساعد (ب)',
    currentCourt: 'المحكمة التأديبية بالمنيا',
    mobile: '01156789012',
    whatsapp: '01156789012',
    governorate: 'المنيا',
    specialization: 'تأديبي',
    currentPosition: 'عضو محكمة',
    workPlace: 'المحكمة التأديبية بالمنيا',
    accountingUnit: null,
    address: 'المنيا — شارع الجمهورية',
    birthDate: new Date('1987-04-12'),
    appointmentDate: new Date('2012-10-01'),
  },
];

const employees = [
  { name: 'السيد عبد المنعم رزق', position: 'مدير النادي', department: 'الإدارة', phone: '01000011122', order: 1 },
  { name: 'هاني مصطفى عبد الجواد', position: 'نائب مدير النادي', department: 'الإدارة', phone: '01000022233', order: 2 },
  { name: 'منى أحمد عبد اللطيف', position: 'سكرتارية', department: 'الإدارة', phone: '01000033344', order: 3 },
  { name: 'محمود سيد فهمي', position: 'محاسب', department: 'الحسابات', phone: '01000044455', order: 4 },
  { name: 'أيمن صلاح الدين محمد', position: 'مسؤول الحجوزات', department: 'خدمات الأعضاء', phone: '01000055566', order: 5 },
  { name: 'كريم حسن البنا', position: 'مشرف الصالة الاجتماعية', department: 'خدمات الأعضاء', phone: '01000066677', order: 6 },
];

const boardMembers = [
  { name: 'المستشار / عبد الرحمن محمد البدوي', clubRole: 'رئيس مجلس الإدارة', courtRole: 'نائب رئيس مجلس الدولة', order: 1 },
  { name: 'المستشار / سامح عبد العظيم قنديل', clubRole: 'نائب رئيس مجلس الإدارة', courtRole: 'وكيل مجلس الدولة', order: 2 },
  { name: 'المستشار / وائل إبراهيم الدسوقي', clubRole: 'أمين الصندوق', courtRole: 'مستشار', order: 3 },
  { name: 'المستشار / محمد عادل أبو زيد', clubRole: 'عضو مجلس الإدارة', courtRole: 'مستشار مساعد (أ)', order: 4 },
  { name: 'المستشار / حسام الدين فتحي عبد العال', clubRole: 'عضو مجلس الإدارة', courtRole: 'نائب', order: 5 },
];

function daysFromNow(days, hour = 18) {
  const d = new Date();
  d.setDate(d.getDate() + days);
  d.setHours(hour, 0, 0, 0);
  return d;
}

const events = [
  {
    title: 'قرار مجلس الإدارة بشأن اشتراكات عام 2026',
    description:
      'قرر مجلس إدارة النادي الإبقاء على قيمة الاشتراك السنوي دون زيادة لعام 2026، مع إتاحة السداد إلكترونيًا عبر التطبيق قريبًا. يسري القرار اعتبارًا من أول يوليو.',
    category: null,
    startsAt: null,
  },
  {
    title: 'افتتاح القاعة الاجتماعية الجديدة بمقر النادي',
    description:
      'تم بحمد الله افتتاح القاعة الاجتماعية الجديدة بالدور الثاني بعد أعمال التطوير، وهي متاحة الآن لحجز المناسبات الخاصة بالأعضاء عبر مكتب الحجوزات.',
    category: null,
    startsAt: null,
  },
  {
    title: 'اجتماع الجمعية العمومية السنوية',
    description:
      'يتشرف مجلس الإدارة بدعوة السادة الأعضاء لحضور اجتماع الجمعية العمومية السنوية لمناقشة الميزانية وخطة العام الجديد. الحضور للأعضاء العاملين فقط.',
    category: 'اجتماع',
    location: 'مقر النادي — القاعة الكبرى',
    startsAt: daysFromNow(5),
  },
  {
    title: 'ندوة: التحول الرقمي في القضاء الإداري',
    description:
      'ندوة موسعة حول التحول الرقمي ومنظومة التقاضي الإلكتروني بمجلس الدولة، بمشاركة نخبة من السادة المستشارين وخبراء التحول الرقمي.',
    category: 'ندوة',
    location: 'قاعة المؤتمرات',
    startsAt: daysFromNow(12, 11),
  },
  {
    title: 'حفل تكريم السادة المستشارين المحالين إلى التقاعد',
    description:
      'يقيم النادي حفل تكريم للسادة المستشارين المحالين إلى التقاعد هذا العام، تقديرًا لعطائهم الممتد في خدمة مجلس الدولة. الدعوة عامة لجميع الأعضاء وأسرهم.',
    category: 'احتفال',
    location: 'حديقة النادي',
    startsAt: daysFromNow(20),
  },
  {
    title: 'رحلة النادي السنوية إلى الغردقة',
    description:
      'ينظم النادي رحلته السنوية إلى مدينة الغردقة لمدة 4 أيام / 3 ليالٍ بفندق 5 نجوم بأسعار مخفضة للأعضاء وأسرهم. الحجز بمكتب الحجوزات حتى نفاد الأماكن.',
    category: 'رحلة',
    location: 'الغردقة',
    startsAt: daysFromNow(30, 8),
  },
  {
    title: 'دورة تدريبية: مهارات الصياغة القانونية',
    description:
      'اختتم النادي الدورة التدريبية المتخصصة في مهارات الصياغة القانونية وكتابة الأحكام بمشاركة 40 عضوًا من مختلف المحاكم.',
    category: 'تدريب',
    location: 'قاعة التدريب',
    startsAt: daysFromNow(-3, 10),
  },
];

const contracts = [
  {
    title: 'بروتوكول تعاون طبي — مستشفى النيل التخصصي',
    description: 'خصم 30% على الفحوصات والإقامة لأعضاء النادي وأسرهم عند إبراز كارنيه العضوية.',
    category: 'خدمات طبية',
    file: 'demo-contract-medical.pdf',
  },
  {
    title: 'اتفاقية خصومات فندقية — سلسلة فنادق النخبة',
    description: 'أسعار خاصة للأعضاء تصل إلى 25% بفنادق السلسلة في القاهرة والساحل الشمالي والغردقة طوال العام.',
    category: 'فنادق ومصايف',
    file: 'demo-contract-hotels.pdf',
  },
  {
    title: 'عقد خصم — معارض السيارات المتحدة',
    description: 'خصومات وتسهيلات سداد حصرية لأعضاء النادي على موديلات 2026 حتى نهاية العام.',
    category: 'سيارات',
    file: 'demo-contract-cars.pdf',
  },
];

async function main() {
  const admin = await prisma.user.findUnique({
    where: { email: 'admin@maglesdawla.local' },
  });

  // 1) Members
  const passwordHash = await bcrypt.hash(DEMO_PASSWORD, 12);
  const demoUsers = [];
  for (const m of members) {
    const email = `${m.nationalId}@maglesdawla.local`;
    const { nationalId, ...profile } = m;
    const existing = await prisma.user.findUnique({ where: { email } });
    if (existing) {
      demoUsers.push(existing);
      console.log('member exists:', m.fullNameAr);
      continue;
    }
    const u = await prisma.user.create({
      data: {
        email,
        nationalId,
        passwordHash,
        role: 'MEMBER',
        status: 'APPROVED',
        member: { create: profile },
      },
    });
    demoUsers.push(u);
    console.log('member created:', m.fullNameAr);
  }

  // 2) Employees
  for (const e of employees) {
    const existing = await prisma.employee.findFirst({ where: { name: e.name } });
    if (existing) continue;
    await prisma.employee.create({ data: e });
    console.log('employee created:', e.name);
  }

  // 3) Board members
  for (const b of boardMembers) {
    const existing = await prisma.boardMember.findFirst({ where: { name: b.name } });
    if (existing) continue;
    await prisma.boardMember.create({ data: b });
    console.log('board member created:', b.name);
  }

  // 4) Events / news
  for (const ev of events) {
    const existing = await prisma.event.findFirst({ where: { title: ev.title } });
    if (existing) continue;
    await prisma.event.create({ data: { ...ev, createdById: admin?.id ?? null } });
    console.log('event created:', ev.title);
  }

  // 5) Contracts (files must exist in the upload dir)
  for (const c of contracts) {
    const existing = await prisma.contract.findFirst({ where: { title: c.title } });
    if (existing) continue;
    const { file, ...data } = c;
    await prisma.contract.create({
      data: { ...data, fileUrl: `/api/files/${file}`, uploadedById: admin?.id ?? null },
    });
    console.log('contract created:', c.title);
  }

  // 6) Suggestions from demo members
  const suggestions = [
    {
      type: 'SUGGESTION',
      subject: 'إنشاء ملعب بادل بالنادي',
      body: 'أقترح إنشاء ملعب بادل بجوار حمام السباحة نظرًا لإقبال الأعضاء على اللعبة، مع نظام حجز بالساعة عبر التطبيق.',
      userIdx: 0,
    },
    {
      type: 'SUGGESTION',
      subject: 'تفعيل الدفع الإلكتروني للاشتراكات',
      body: 'يرجى إتاحة سداد الاشتراك السنوي ورسوم المناسبات إلكترونيًا عبر التطبيق بدلًا من الحضور لمقر النادي.',
      userIdx: 2,
    },
    {
      type: 'COMPLAINT',
      subject: 'ضعف الإضاءة في الجراج',
      body: 'الإضاءة في جراج النادي ضعيفة مساءً وتحتاج إلى صيانة عاجلة حفاظًا على سلامة الأعضاء وسياراتهم.',
      userIdx: 4,
      isAnonymous: true,
    },
  ];
  for (const s of suggestions) {
    const author = demoUsers[s.userIdx];
    if (!author) continue;
    const existing = await prisma.suggestion.findFirst({ where: { subject: s.subject } });
    if (existing) continue;
    const { userIdx, ...data } = s;
    await prisma.suggestion.create({ data: { ...data, userId: author.id } });
    console.log('suggestion created:', s.subject);
  }

  const counts = {
    users: await prisma.user.count(),
    members: await prisma.member.count(),
    employees: await prisma.employee.count(),
    board: await prisma.boardMember.count(),
    events: await prisma.event.count(),
    contracts: await prisma.contract.count(),
    suggestions: await prisma.suggestion.count(),
  };
  console.log('done. totals:', JSON.stringify(counts));
  console.log(`demo member login => nationalId: ${members[0].nationalId} / password: ${DEMO_PASSWORD}`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
