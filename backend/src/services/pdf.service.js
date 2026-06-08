const PDFDocument = require('pdfkit');

function formatDate(d) {
  if (!d) return '-';
  return new Date(d).toLocaleDateString('ar-EG');
}

function memberCardPDF(member, stream) {
  const doc = new PDFDocument({ size: 'A4', margin: 50, layout: 'portrait' });
  doc.pipe(stream);

  doc.fontSize(22).text('بطاقة عضو - نادي القضاة', { align: 'center', features: ['rtla'] });
  doc.moveDown(1.5);

  const rows = [
    ['الاسم بالعربية', member.fullNameAr],
    ['الاسم بالإنجليزية', member.fullNameEn || '-'],
    ['الدرجة الوظيفية', member.judicialRank],
    ['المحكمة', member.currentCourt],
    ['المنصب الحالي', member.currentPosition || '-'],
    ['التخصص', member.specialization || '-'],
    ['المحافظة', member.governorate || '-'],
    ['تاريخ التعيين', formatDate(member.appointmentDate)],
    ['تاريخ الميلاد', formatDate(member.birthDate)],
    ['الموبايل', member.mobile],
    ['واتساب', member.whatsapp || '-'],
    ['البريد الإلكتروني', member.user?.email || member.emailSecondary || '-'],
    ['العنوان', member.address || '-'],
  ];

  doc.fontSize(12);
  rows.forEach(([k, v]) => {
    doc.text(`${k}: ${v}`, { align: 'right', features: ['rtla'] });
    doc.moveDown(0.5);
  });

  doc.moveDown(2);
  doc.fontSize(10).fillColor('#666').text(
    `تم إصدار البطاقة في ${new Date().toLocaleString('ar-EG')}`,
    { align: 'center' }
  );

  doc.end();
}

function directoryPDF(members, stream) {
  const doc = new PDFDocument({ size: 'A4', margin: 40 });
  doc.pipe(stream);

  doc.fontSize(20).text('دليل أعضاء نادي القضاة', { align: 'center', features: ['rtla'] });
  doc.moveDown(1);
  doc.fontSize(10).fillColor('#666').text(
    `إجمالي الأعضاء: ${members.length} - ${new Date().toLocaleDateString('ar-EG')}`,
    { align: 'center' }
  );
  doc.moveDown(1.5);
  doc.fillColor('#000');

  members.forEach((m, idx) => {
    doc.fontSize(12).text(
      `${idx + 1}. ${m.fullNameAr} - ${m.judicialRank}`,
      { align: 'right', features: ['rtla'] }
    );
    doc.fontSize(10).fillColor('#444').text(
      `${m.currentCourt} | ${m.governorate || '-'} | ${m.mobile}`,
      { align: 'right', features: ['rtla'] }
    );
    doc.fillColor('#000');
    doc.moveDown(0.5);
    if ((idx + 1) % 20 === 0 && idx < members.length - 1) doc.addPage();
  });

  doc.end();
}

module.exports = { memberCardPDF, directoryPDF };
