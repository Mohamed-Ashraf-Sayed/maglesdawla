// Sets work hours for the demo employees (skips any that already have hours).
// Run inside the api container: node prisma/seed-demo-hours.js
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

const hours = {
  'السيد عبد المنعم رزق': 'الأحد - الخميس، 9 ص - 5 م',
  'هاني مصطفى عبد الجواد': 'الأحد - الخميس، 10 ص - 6 م',
  'منى أحمد عبد اللطيف': 'الأحد - الخميس، 9 ص - 3 م',
  'محمود سيد فهمي': 'الأحد - الخميس، 9 ص - 4 م',
  'أيمن صلاح الدين محمد': 'يوميًا عدا الجمعة، 10 ص - 8 م',
  'كريم حسن البنا': 'يوميًا، 12 ظ - 10 م',
};

async function main() {
  for (const [name, workHours] of Object.entries(hours)) {
    const e = await prisma.employee.findFirst({ where: { name } });
    if (!e) {
      console.log('not found:', name);
      continue;
    }
    if (e.workHours) {
      console.log('already set:', name);
      continue;
    }
    await prisma.employee.update({ where: { id: e.id }, data: { workHours } });
    console.log('hours set:', name);
  }
  console.log('done.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
