// Demo chat data seeder — idempotent (skips groups that already exist).
// Run inside the api container: node prisma/seed-demo-chat.js
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const h = 3600 * 1000;
const ago = (hours) => new Date(Date.now() - hours * h);

async function main() {
  const admin = await prisma.user.findUnique({
    where: { email: 'admin@maglesdawla.local' },
  });
  if (!admin) throw new Error('admin user not found');

  // All approved member users (the 8 demo members + any real test members).
  const members = await prisma.user.findMany({
    where: { role: 'MEMBER', status: 'APPROVED' },
    include: { member: true },
    orderBy: { createdAt: 'asc' },
  });
  if (members.length === 0) throw new Error('no approved members found');

  const byName = (part) =>
    members.find((m) => m.member?.fullNameAr?.includes(part)) ?? members[0];

  const ahmed = byName('أحمد محمود');
  const gendy = byName('الجندي');
  const naggar = byName('النجار');
  const sherif = byName('الشريف');
  const omar = byName('عمر فاروق');
  const yasser = byName('درويش');
  const hisham = byName('عامر');
  const tarek = byName('غنيم');

  const groups = [
    {
      name: 'إعلانات النادي',
      description: 'الإعلانات والقرارات الرسمية من إدارة النادي',
      memberIds: [admin.id, ...members.map((m) => m.id)], // admin + everyone
      messages: [
        { a: admin.id, t: 46, b: 'مرحبًا بالسادة الأعضاء في المجموعة الرسمية لإعلانات النادي. ستصلكم هنا كل الأخبار والقرارات أولًا بأول.' },
        { a: admin.id, t: 30, b: 'تذكير: اجتماع الجمعية العمومية السنوية يوم الأحد القادم بالقاعة الكبرى في تمام السادسة مساءً. الحضور للأعضاء العاملين.' },
        { a: ahmed.id, t: 29, b: 'جزاكم الله خيرًا، هل يمكن الاطلاع على جدول الأعمال قبل الاجتماع؟' },
        { a: admin.id, t: 28, b: 'سيُرفع جدول الأعمال في قسم التعاقدات والمستندات قبل الاجتماع بيومين إن شاء الله.' },
        { a: admin.id, t: 6, b: 'تم فتح باب الحجز لرحلة الغردقة السنوية — الأماكن محدودة، والحجز عبر مكتب الحجوزات أو من خلال التطبيق قريبًا.' },
        { a: sherif.id, t: 5, b: 'خبر ممتاز، هل الرحلة شاملة الانتقالات؟' },
        { a: admin.id, t: 4.5, b: 'نعم، شاملة الانتقالات والإقامة بفندق 5 نجوم — التفاصيل كاملة في قسم الأخبار.' },
      ],
    },
    {
      name: 'مستشارو بني سويف',
      description: 'تنسيق أعضاء النادي العاملين بدوائر بني سويف وما حولها',
      memberIds: [admin.id, ahmed.id, omar.id, yasser.id, tarek.id],
      messages: [
        { a: ahmed.id, t: 26, b: 'السلام عليكم، من سيحضر معنا جلسات الأسبوع القادم ببني سويف؟' },
        { a: omar.id, t: 25, b: 'وعليكم السلام، أنا موجود طوال الأسبوع إن شاء الله.' },
        { a: yasser.id, t: 24, b: 'سأكون هناك يومي الاثنين والثلاثاء فقط، لو في تنسيق للانتقالات أنا جاهز.' },
        { a: tarek.id, t: 22, b: 'أقترح نتقابل على الغداء في النادي يوم الاثنين بعد الجلسات.' },
        { a: ahmed.id, t: 21, b: 'اتفقنا، أحجز الطاولة من مكتب الحجوزات وأبلغكم.' },
        { a: omar.id, t: 3, b: 'تذكير بموعد الغداء غدًا الساعة الثالثة 👍' },
      ],
    },
    {
      name: 'لجنة الرحلات والمناسبات',
      description: 'الإعداد والتنظيم لرحلات النادي ومناسباته',
      memberIds: [admin.id, gendy.id, naggar.id, sherif.id, hisham.id],
      messages: [
        { a: admin.id, t: 50, b: 'أهلًا بأعضاء لجنة الرحلات. أول مهمة: تجهيز برنامج رحلة الغردقة وتحديد الفندق النهائي.' },
        { a: gendy.id, t: 49, b: 'تواصلت مع فندقين، العرض الأفضل حتى الآن 4 أيام / 3 ليالٍ شامل الإفطار والعشاء.' },
        { a: naggar.id, t: 48, b: 'ممتاز، المهم يكون الفندق على البحر مباشرة وفيه ألعاب للأطفال.' },
        { a: hisham.id, t: 47, b: 'أقترح نضيف يومًا اختياريًا للغوص أو رحلة بحرية للجزر.' },
        { a: gendy.id, t: 10, b: 'تم الاتفاق مبدئيًا مع الفندق، وأرسلت العرض النهائي للإدارة للاعتماد.' },
        { a: admin.id, t: 8, b: 'تم الاعتماد ✅ والإعلان نُشر في الأخبار. شكرًا لمجهودكم جميعًا.' },
        { a: sherif.id, t: 7.5, b: 'بالتوفيق، متوقع إقبال كبير هذه السنة.' },
      ],
    },
  ];

  for (const g of groups) {
    const existing = await prisma.chatGroup.findFirst({ where: { name: g.name } });
    if (existing) {
      // Repair pass: make sure every intended member (incl. admin) is in.
      for (const uid of new Set(g.memberIds)) {
        const isMember = await prisma.chatGroupMember.findUnique({
          where: { groupId_userId: { groupId: existing.id, userId: uid } },
        });
        if (!isMember) {
          await prisma.chatGroupMember.create({
            data: {
              groupId: existing.id,
              userId: uid,
              isAdmin: uid === admin.id,
              lastReadAt: ago(4),
            },
          });
          console.log(`added missing member to ${g.name}`);
        }
      }
      console.log('group exists:', g.name);
      continue;
    }
    const uniqueIds = [...new Set(g.memberIds)];
    const group = await prisma.chatGroup.create({
      data: {
        name: g.name,
        description: g.description,
        createdById: admin.id,
        createdAt: ago(52),
        members: {
          create: uniqueIds.map((uid) => ({
            userId: uid,
            isAdmin: uid === admin.id,
            // Most members have read everything except the freshest messages;
            // a couple lag behind so unread counts/read receipts vary.
            lastReadAt: uid === admin.id ? ago(4) : ago(Math.random() < 0.5 ? 2 : 12),
          })),
        },
      },
    });
    for (const m of g.messages) {
      await prisma.chatMessage.create({
        data: {
          groupId: group.id,
          authorId: m.a,
          body: m.b,
          createdAt: ago(m.t),
        },
      });
    }
    console.log(`group created: ${g.name} (${uniqueIds.length} members, ${g.messages.length} messages)`);
  }

  const counts = {
    groups: await prisma.chatGroup.count(),
    groupMembers: await prisma.chatGroupMember.count(),
    messages: await prisma.chatMessage.count(),
  };
  console.log('done. totals:', JSON.stringify(counts));
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
