const bcrypt = require('bcryptjs');
const { PrismaClient } = require('@prisma/client');

const prisma = new PrismaClient();

async function main() {
  const adminEmail = 'admin@maglesdawla.local';
  const existing = await prisma.user.findUnique({ where: { email: adminEmail } });
  if (existing) {
    console.log('admin already exists:', adminEmail);
    return;
  }
  const passwordHash = await bcrypt.hash('Admin@12345', 12);
  const user = await prisma.user.create({
    data: {
      email: adminEmail,
      passwordHash,
      role: 'SUPER_ADMIN',
      status: 'APPROVED',
      member: {
        create: {
          fullNameAr: 'مسؤول النظام',
          judicialRank: 'مستشار',
          currentCourt: 'مجلس الدولة',
          mobile: '0100000000',
          whatsapp: '0100000000',
        },
      },
    },
  });
  console.log('admin created:', user.email, '/ password: Admin@12345');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
