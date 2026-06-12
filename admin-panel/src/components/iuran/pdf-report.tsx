'use client';

import { useRef, useState } from 'react';
import html2canvas from 'html2canvas';
import jsPDF from 'jspdf';

interface PDFReportProps {
  month: number;
  year: number;
  income: number;
  expense: number;
  kasCumulative: number;
  totalResidents: number;
  paidCount: number;
  incomeByCat: { name: string; value: number; count: number }[];
  expenseByCat: { name: string; value: number }[];
  expenditureDetails: { name: string; amount: number; desc: string; date: string }[];
  trend: { label: string; income: number; expense: number }[];
}

const MONTHS = [
  'Januari','Februari','Maret','April','Mei','Juni',
  'Juli','Agustus','September','Oktober','November','Desember',
];

export default function PDFReport({
  month, year, income, expense, kasCumulative,
  totalResidents, paidCount, incomeByCat, expenseByCat,
  expenditureDetails, trend,
}: PDFReportProps) {
  const templateRef = useRef<HTMLDivElement>(null);
  const [downloading, setDownloading] = useState(false);

  async function handleDownload() {
    if (!templateRef.current) return;
    setDownloading(true);
    try {
      const canvas = await html2canvas(templateRef.current, { scale: 2, useCORS: true, logging: false, backgroundColor: '#ffffff' });
      const pdf = new jsPDF('p', 'mm', 'a4');
      const imgData = canvas.toDataURL('image/png');
      const imgWidth = 210;
      const imgHeight = (canvas.height * imgWidth) / canvas.width;

      let heightLeft = imgHeight;
      let position = 0;
      pdf.addImage(imgData, 'PNG', 0, position, imgWidth, imgHeight);
      heightLeft -= 297;

      while (heightLeft >= 0) {
        position = heightLeft - imgHeight;
        pdf.addPage();
        pdf.addImage(imgData, 'PNG', 0, position, imgWidth, imgHeight);
        heightLeft -= 297;
      }

      pdf.save(`Laporan_Iuran_${MONTHS[month - 1]}_${year}.pdf`);
    } finally {
      setDownloading(false);
    }
  }

  const fmt = (n: number) => 'Rp ' + n.toLocaleString('id-ID');
  const fmtDate = (d: string) => new Date(d + 'T00:00:00').toLocaleDateString('id-ID', { day: '2-digit', month: 'short', year: 'numeric' });
  const balance = income - expense;
  const paidPct = totalResidents > 0 ? ((paidCount / totalResidents) * 100).toFixed(1) : '0.0';

  return (
    <div>
      <button
        onClick={handleDownload}
        disabled={downloading}
        className="flex items-center gap-1.5 px-3 py-2 bg-primary text-white rounded-btn text-sm font-medium hover:bg-primary/90 transition-colors cursor-pointer print:hidden disabled:opacity-60"
      >
        <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z" /></svg>
        {downloading ? 'Membuat PDF...' : 'Unduh PDF'}
      </button>

      <div ref={templateRef} style={{ position:'fixed', left:'-9999px', top:0, width:'794px', minHeight:'1123px', background:'#fff', fontFamily:'system-ui,-apple-system,sans-serif', color:'#1e293b', padding:'32px', boxSizing:'border-box' }}>
        {/* HEADER */}
        <div style={{ borderBottom:'3px solid #0d9488', paddingBottom:'16px', marginBottom:'20px' }}>
          <div style={{ fontSize:'10px', color:'#64748b', letterSpacing:'1.5px', textTransform:'uppercase', fontWeight:600 }}>Tetangga App</div>
          <div style={{ fontSize:'24px', fontWeight:800, color:'#0f172a', marginTop:'4px' }}>Laporan Iuran Bulanan</div>
          <div style={{ fontSize:'13px', color:'#64748b', marginTop:'4px', fontWeight:500 }}>Periode: {MONTHS[month-1]} {year}</div>
        </div>

        {/* SUMMARY ROW */}
        <div style={{ display:'flex', gap:'10px', marginBottom:'20px' }}>
          {[
            { label:'Total Warga', value:totalResidents.toString(), accent:'#94a3b8', bg:'#f8fafc', border:'#e2e8f0' },
            { label:'Sudah Bayar', value:`${paidCount} (${paidPct}%)`, accent:'#22c55e', bg:'#f0fdf4', border:'#bbf7d0' },
            { label:'Pemasukan', value:fmt(income), accent:'#0d9488', bg:'#ecfdf5', border:'#6ee7b7' },
            { label:'Pengeluaran', value:fmt(expense), accent:'#e11d48', bg:'#fff1f2', border:'#fecdd3' },
            { label:'Saldo Bulan Ini', value:fmt(balance), accent:balance>=0?'#0d9488':'#e11d48', bg:balance>=0?'#f0f9ff':'#fff1f2', border:balance>=0?'#bae6fd':'#fecdd3' },
          ].map((s,i) => (
            <div key={i} style={{ flex:1, background:s.bg, border:'1px solid '+s.border, borderRadius:'8px', padding:'12px', textAlign:'center' }}>
              <div style={{ fontSize:'9px', color:s.accent, textTransform:'uppercase', letterSpacing:'0.5px', fontWeight:600 }}>{s.label}</div>
              <div style={{ fontSize:'14px', fontWeight:700, color:'#0f172a', marginTop:'4px' }}>{s.value}</div>
            </div>
          ))}
        </div>

        {/* KAS CUMULATIVE */}
        <div style={{ background:'#f8fafc', border:'1px dashed #cbd5e1', borderRadius:'8px', padding:'12px 16px', textAlign:'center', marginBottom:'20px' }}>
          <span style={{ fontSize:'11px', color:'#64748b', fontWeight:600 }}>Total Kas Komunitas (kumulatif): </span>
          <span style={{ fontSize:'16px', fontWeight:800, color:'#0f172a' }}>{fmt(kasCumulative)}</span>
        </div>

        {/* INCOME TABLE */}
        <div style={{ marginBottom:'20px' }}>
          <div style={{ fontSize:'13px', fontWeight:700, color:'#0f172a', marginBottom:'8px', display:'flex', alignItems:'center', gap:'8px' }}>
            <div style={{ width:'4px', height:'16px', background:'#0d9488', borderRadius:'2px' }} />
            Rincian Pemasukan per Kategori
          </div>
          <table style={{ width:'100%', borderCollapse:'collapse', fontSize:'12px' }}>
            <thead>
              <tr style={{ background:'#0d9488', color:'#fff' }}>
                <th style={{ padding:'8px 10px', textAlign:'left', fontWeight:600, borderRadius:'6px 0 0 0' }}>Kategori</th>
                <th style={{ padding:'8px 10px', textAlign:'center', fontWeight:600 }}>Jumlah Transaksi</th>
                <th style={{ padding:'8px 10px', textAlign:'right', fontWeight:600 }}>Total (Rp)</th>
                <th style={{ padding:'8px 10px', textAlign:'right', fontWeight:600, borderRadius:'0 6px 0 0' }}>%</th>
              </tr>
            </thead>
            <tbody>
              {incomeByCat.map((row, i) => {
                const pct = income > 0 ? ((row.value / income) * 100).toFixed(1) : '0.0';
                const bg = i % 2 === 0 ? '#fff' : '#f8fafc';
                return (
                  <tr key={i} style={{ background:bg, borderBottom:'1px solid #e2e8f0' }}>
                    <td style={{ padding:'7px 10px' }}>{row.name}</td>
                    <td style={{ padding:'7px 10px', textAlign:'center' }}>{row.count}</td>
                    <td style={{ padding:'7px 10px', textAlign:'right', fontWeight:600, color:'#0f172a' }}>{fmt(row.value)}</td>
                    <td style={{ padding:'7px 10px', textAlign:'right', color:'#64748b' }}>{pct}%</td>
                  </tr>
                );
              })}
              {incomeByCat.length === 0 && (
                <tr><td colSpan={4} style={{ padding:'20px', textAlign:'center', color:'#94a3b8', fontSize:'12px' }}>Tidak ada pemasukan</td></tr>
              )}
              {incomeByCat.length > 0 && (
                <tr style={{ background:'#f0fdf4', fontWeight:700, borderTop:'2px solid #0d9488' }}>
                  <td style={{ padding:'8px 10px' }}>TOTAL</td>
                  <td style={{ padding:'8px 10px', textAlign:'center' }}>{incomeByCat.reduce((s,r)=>s+r.count,0)}</td>
                  <td style={{ padding:'8px 10px', textAlign:'right', color:'#0d9488' }}>{fmt(income)}</td>
                  <td style={{ padding:'8px 10px', textAlign:'right', color:'#0d9488' }}>100%</td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {/* EXPENSE TABLE */}
        <div style={{ marginBottom:'20px' }}>
          <div style={{ fontSize:'13px', fontWeight:700, color:'#0f172a', marginBottom:'8px', display:'flex', alignItems:'center', gap:'8px' }}>
            <div style={{ width:'4px', height:'16px', background:'#e11d48', borderRadius:'2px' }} />
            Rincian Pengeluaran per Kategori
          </div>
          <table style={{ width:'100%', borderCollapse:'collapse', fontSize:'12px' }}>
            <thead>
              <tr style={{ background:'#e11d48', color:'#fff' }}>
                <th style={{ padding:'8px 10px', textAlign:'left', fontWeight:600, borderRadius:'6px 0 0 0' }}>Kategori</th>
                <th style={{ padding:'8px 10px', textAlign:'right', fontWeight:600 }}>Total (Rp)</th>
                <th style={{ padding:'8px 10px', textAlign:'right', fontWeight:600, borderRadius:'0 6px 0 0' }}>%</th>
              </tr>
            </thead>
            <tbody>
              {expenseByCat.map((row, i) => {
                const pct = expense > 0 ? ((row.value / expense) * 100).toFixed(1) : '0.0';
                const bg = i % 2 === 0 ? '#fff' : '#f8fafc';
                return (
                  <tr key={i} style={{ background:bg, borderBottom:'1px solid #e2e8f0' }}>
                    <td style={{ padding:'7px 10px' }}>{row.name}</td>
                    <td style={{ padding:'7px 10px', textAlign:'right', fontWeight:600, color:'#0f172a' }}>{fmt(row.value)}</td>
                    <td style={{ padding:'7px 10px', textAlign:'right', color:'#64748b' }}>{pct}%</td>
                  </tr>
                );
              })}
              {expenseByCat.length === 0 && (
                <tr><td colSpan={3} style={{ padding:'20px', textAlign:'center', color:'#94a3b8', fontSize:'12px' }}>Tidak ada pengeluaran</td></tr>
              )}
              {expenseByCat.length > 0 && (
                <tr style={{ background:'#fff1f2', fontWeight:700, borderTop:'2px solid #e11d48' }}>
                  <td style={{ padding:'8px 10px' }}>TOTAL</td>
                  <td style={{ padding:'8px 10px', textAlign:'right', color:'#e11d48' }}>{fmt(expense)}</td>
                  <td style={{ padding:'8px 10px', textAlign:'right', color:'#e11d48' }}>100%</td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {/* EXPENSE DETAILS */}
        {expenditureDetails.length > 0 && (
          <div style={{ marginBottom:'20px' }}>
            <div style={{ fontSize:'13px', fontWeight:700, color:'#0f172a', marginBottom:'8px', display:'flex', alignItems:'center', gap:'8px' }}>
              <div style={{ width:'4px', height:'16px', background:'#dc2626', borderRadius:'2px' }} />
              Detail Transaksi Pengeluaran
            </div>
            <table style={{ width:'100%', borderCollapse:'collapse', fontSize:'11px' }}>
              <thead>
                <tr style={{ background:'#fef2f2' }}>
                  <th style={{ padding:'6px 8px', textAlign:'left', borderBottom:'2px solid #fecaca', color:'#991b1b', fontWeight:600 }}>Tanggal</th>
                  <th style={{ padding:'6px 8px', textAlign:'left', borderBottom:'2px solid #fecaca', color:'#991b1b', fontWeight:600 }}>Kategori</th>
                  <th style={{ padding:'6px 8px', textAlign:'left', borderBottom:'2px solid #fecaca', color:'#991b1b', fontWeight:600 }}>Keterangan</th>
                  <th style={{ padding:'6px 8px', textAlign:'right', borderBottom:'2px solid #fecaca', color:'#991b1b', fontWeight:600 }}>Nominal</th>
                </tr>
              </thead>
              <tbody>
                {expenditureDetails.map((row: any, i: number) => (
                  <tr key={i} style={{ background: i % 2 === 0 ? '#fff' : '#fafafa', borderBottom:'1px solid #f1f5f9' }}>
                    <td style={{ padding:'5px 8px', color:'#64748b' }}>{fmtDate(row.date)}</td>
                    <td style={{ padding:'5px 8px' }}>{row.name}</td>
                    <td style={{ padding:'5px 8px', color:'#475569' }}>{row.desc || '-'}</td>
                    <td style={{ padding:'5px 8px', textAlign:'right', fontWeight:600, color:'#dc2626' }}>{fmt(row.amount)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* TREND TABLE */}
        <div style={{ marginBottom:'20px' }}>
          <div style={{ fontSize:'13px', fontWeight:700, color:'#0f172a', marginBottom:'8px', display:'flex', alignItems:'center', gap:'8px' }}>
            <div style={{ width:'4px', height:'16px', background:'#6366f1', borderRadius:'2px' }} />
            Tren 6 Bulan Terakhir
          </div>
          <table style={{ width:'100%', borderCollapse:'collapse', fontSize:'12px' }}>
            <thead>
              <tr style={{ background:'#f1f5f9' }}>
                <th style={{ padding:'7px 10px', textAlign:'left', fontWeight:600, color:'#475569', borderBottom:'2px solid #e2e8f0' }}>Periode</th>
                <th style={{ padding:'7px 10px', textAlign:'right', fontWeight:600, color:'#0d9488', borderBottom:'2px solid #e2e8f0' }}>Pemasukan</th>
                <th style={{ padding:'7px 10px', textAlign:'right', fontWeight:600, color:'#e11d48', borderBottom:'2px solid #e2e8f0' }}>Pengeluaran</th>
                <th style={{ padding:'7px 10px', textAlign:'right', fontWeight:600, color:'#475569', borderBottom:'2px solid #e2e8f0' }}>Saldo</th>
              </tr>
            </thead>
            <tbody>
              {trend.map((row, i) => {
                const sal = row.income - row.expense;
                const bg = i % 2 === 0 ? '#fff' : '#f8fafc';
                return (
                  <tr key={i} style={{ background:bg, borderBottom:'1px solid #e2e8f0' }}>
                    <td style={{ padding:'6px 10px', fontWeight:600 }}>{row.label}</td>
                    <td style={{ padding:'6px 10px', textAlign:'right', color:'#0d9488', fontWeight:600 }}>{fmt(row.income)}</td>
                    <td style={{ padding:'6px 10px', textAlign:'right', color:'#e11d48', fontWeight:600 }}>{fmt(row.expense)}</td>
                    <td style={{ padding:'6px 10px', textAlign:'right', color:sal >= 0 ? '#0d9488' : '#e11d48', fontWeight:700 }}>{fmt(sal)}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>

        {/* FOOTER */}
        <div style={{ borderTop:'1px solid #e2e8f0', paddingTop:'12px', display:'flex', justifyContent:'space-between', alignItems:'center', fontSize:'10px', color:'#94a3b8' }}>
          <span>Dicetak pada {new Date().toLocaleDateString('id-ID', { day:'numeric', month:'long', year:'numeric' })}</span>
          <span>Tetangga App © {new Date().getFullYear()} — Dokumen rahasia</span>
        </div>
      </div>
    </div>
  );
}
