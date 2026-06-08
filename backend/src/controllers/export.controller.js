const prisma = require('../config/db');
const pdfSvc = require('../services/pdf.service');

async function memberPdf(req, res) {
  const member = await prisma.member.findUnique({
    where: { id: req.params.id },
    include: { user: { select: { email: true, status: true } } },
  });
  if (!member || member.user.status !== 'APPROVED') {
    return res.status(404).json({ error: 'not_found' });
  }
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', `attachment; filename="member-${member.id}.pdf"`);
  pdfSvc.memberCardPDF(member, res);
}

async function directoryPdf(_req, res) {
  const members = await prisma.member.findMany({
    where: { user: { status: 'APPROVED' } },
    orderBy: { fullNameAr: 'asc' },
  });
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', 'attachment; filename="maglesdawla-directory.pdf"');
  pdfSvc.directoryPDF(members, res);
}

module.exports = { memberPdf, directoryPdf };
