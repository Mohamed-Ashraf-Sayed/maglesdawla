// Run once on the server: `docker compose exec backend node scripts/seed-employees.js`
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const data = [
  // المديرون الإداريون
  { name: 'عمر سعد دسوقي', position: 'مدير إداري', department: 'الإدارة', phone: '+201220868646', order: 1 },
  { name: 'أحمد بكري عوض', position: 'مدير إداري', department: 'الإدارة', phone: '01276000665', order: 2 },
  { name: 'وائل أحمد خليل', position: 'مدير إداري', department: 'الإدارة', phone: '+201220595652', order: 3 },

  // العمال
  { name: 'خلف رضوان أحمد', position: 'عامل', department: 'العمال', phone: '01212886446', order: 10 },
  { name: 'شعبان فراج سيد', position: 'عامل', department: 'العمال', phone: '01271762973', order: 11 },
  { name: 'محمود رمضان عبد الجواد', position: 'عامل', department: 'العمال', phone: '01276342102', order: 12 },
  { name: 'سيد حسن جبريل', position: 'عامل', department: 'العمال', phone: '01273391746', order: 13 },
  { name: 'جمعة عشري منجود', position: 'عامل', department: 'العمال', phone: '01280339415', order: 14 },
];

async function main() {
  const count = await prisma.employee.count();
  if (count > 0) {
    console.log(`employees already seeded (${count} rows). skipping.`);
    return;
  }
  for (const e of data) {
    await prisma.employee.create({ data: e });
    console.log('inserted:', e.name);
  }
  console.log(`done. inserted ${data.length} employees.`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
