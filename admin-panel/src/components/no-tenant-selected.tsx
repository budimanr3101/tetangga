'use client';

import Link from 'next/link';
import { BuildingOfficeIcon } from '@heroicons/react/24/outline';

/**
 * Reusable component shown when no tenant is selected (or stored tenant is deactivated).
 * Displays a centered prompt directing the user to select a tenant.
 */
export function NoTenantSelected() {
  return (
    <div className="flex items-center justify-center min-h-[60vh] animate-fade-in">
      <div className="bg-white rounded-card border border-border shadow-card p-8 max-w-sm w-full text-center">
        <div className="mx-auto w-14 h-14 rounded-full bg-primary-50 flex items-center justify-center mb-4">
          <BuildingOfficeIcon className="w-7 h-7 text-primary" />
        </div>
        <h2 className="text-lg font-semibold text-text-primary mb-2">
          Pilih komunitas terlebih dahulu
        </h2>
        <p className="text-sm text-text-secondary mb-6">
          Anda belum memilih komunitas yang aktif. Pilih komunitas untuk melihat data dan mengelola pengaturan.
        </p>
        <Link
          href="/platform/switch"
          className="inline-flex items-center justify-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark transition-colors duration-150 cursor-pointer"
        >
          <BuildingOfficeIcon className="w-4 h-4" />
          Pilih Komunitas
        </Link>
      </div>
    </div>
  );
}
