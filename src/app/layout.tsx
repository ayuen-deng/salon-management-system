import type { Metadata } from 'next';
import './globals.css';
import { ToastHost } from '@/shared/views/ui/toast-host';

export const metadata: Metadata = {
  title: 'Mzuri Unisex Salon | Mbarara',
  description: 'Salon Operations & Management System for Mzuri Unisex Salon, Mbarara.',
  manifest: '/manifest.json',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body className="min-h-screen antialiased bg-[#F6F8FB] text-[#0A0E14] font-sans selection:bg-[#EEF3FF] selection:text-[#1F4FD8]">
        {children}
        <ToastHost />
      </body>
    </html>
  );
}
