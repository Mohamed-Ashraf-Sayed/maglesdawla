// One-shot script to migrate old /uploads/* URLs to /api/files/*
// Usage: node scripts/migrate-file-urls.js

const { PrismaClient } = require('@prisma/client');
const prisma = new PrismaClient();

async function main() {
  let total = 0;

  // members.photoUrl
  const members = await prisma.member.findMany({
    where: { photoUrl: { startsWith: '/uploads/' } },
  });
  for (const m of members) {
    const newUrl = m.photoUrl.replace(/^\/uploads\//, '/api/files/');
    await prisma.member.update({ where: { id: m.id }, data: { photoUrl: newUrl } });
    total++;
  }

  // contracts.fileUrl
  const contracts = await prisma.contract.findMany({
    where: { fileUrl: { startsWith: '/uploads/' } },
  });
  for (const c of contracts) {
    const newUrl = c.fileUrl.replace(/^\/uploads\//, '/api/files/');
    await prisma.contract.update({ where: { id: c.id }, data: { fileUrl: newUrl } });
    total++;
  }

  // news.imageUrl
  const news = await prisma.news.findMany({
    where: { imageUrl: { startsWith: '/uploads/' } },
  });
  for (const n of news) {
    const newUrl = n.imageUrl.replace(/^\/uploads\//, '/api/files/');
    await prisma.news.update({ where: { id: n.id }, data: { imageUrl: newUrl } });
    total++;
  }

  // events.imageUrl
  const events = await prisma.event.findMany({
    where: { imageUrl: { startsWith: '/uploads/' } },
  });
  for (const e of events) {
    const newUrl = e.imageUrl.replace(/^\/uploads\//, '/api/files/');
    await prisma.event.update({ where: { id: e.id }, data: { imageUrl: newUrl } });
    total++;
  }

  console.log(`Migrated ${total} file URLs`);
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
