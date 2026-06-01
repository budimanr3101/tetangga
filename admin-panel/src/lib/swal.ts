import Swal, { type SweetAlertOptions } from 'sweetalert2';

/**
 * Brand-themed SweetAlert2 wrapper.
 *
 * Centralises styling so every dialog across the admin panel shares the same
 * teal brand, rounded-card geometry, and button treatment. Use these helpers
 * instead of the raw `Swal.fire` / `alert()` / `confirm()` so feedback stays
 * consistent (engineering-practices.md §6 "rule of three" — dialogs appear in
 * many pages).
 */

// Shared visual config mapped to the Tailwind design tokens.
const brand = {
  primary: '#0D9488',
  primaryDark: '#0F766E',
  error: '#EF4444',
  text: '#0F172A',
  textSecondary: '#475569',
};

const baseConfig: SweetAlertOptions = {
  buttonsStyling: false,
  reverseButtons: true,
  customClass: {
    popup: 'rounded-card !shadow-card-elevated',
    title: '!text-lg !font-semibold',
    htmlContainer: '!text-sm !text-text-secondary',
    confirmButton:
      'inline-flex items-center justify-center px-5 py-2.5 rounded-btn text-sm font-medium text-white bg-primary hover:bg-primary-dark transition-colors cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-primary/40 focus-visible:ring-offset-2',
    cancelButton:
      'inline-flex items-center justify-center px-5 py-2.5 rounded-btn text-sm font-medium text-text-secondary border border-border bg-white hover:bg-surface-variant transition-colors cursor-pointer mr-3',
    denyButton:
      'inline-flex items-center justify-center px-5 py-2.5 rounded-btn text-sm font-medium text-white bg-error hover:bg-red-600 transition-colors cursor-pointer',
  },
};

/** Success toast-style confirmation (auto-dismiss). */
export function swalSuccess(title: string, text?: string) {
  return Swal.fire({
    ...baseConfig,
    icon: 'success',
    iconColor: brand.primary,
    title,
    text,
    timer: 1800,
    timerProgressBar: true,
    showConfirmButton: false,
  });
}

/** Blocking error dialog with a single dismiss button. */
export function swalError(title: string, text?: string) {
  return Swal.fire({
    ...baseConfig,
    icon: 'error',
    iconColor: brand.error,
    title,
    text,
    confirmButtonText: 'Mengerti',
  });
}

/** Destructive / confirmation dialog. Returns true when the user confirms. */
export async function swalConfirm(opts: {
  title: string;
  text?: string;
  confirmText?: string;
  cancelText?: string;
  destructive?: boolean;
}): Promise<boolean> {
  const result = await Swal.fire({
    ...baseConfig,
    icon: opts.destructive ? 'warning' : 'question',
    iconColor: opts.destructive ? brand.error : brand.primary,
    title: opts.title,
    text: opts.text,
    showCancelButton: true,
    confirmButtonText: opts.confirmText ?? 'Konfirmasi',
    cancelButtonText: opts.cancelText ?? 'Batal',
    customClass: {
      ...baseConfig.customClass,
      confirmButton: opts.destructive
        ? 'inline-flex items-center justify-center px-5 py-2.5 rounded-btn text-sm font-medium text-white bg-error hover:bg-red-600 transition-colors cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-error/40 focus-visible:ring-offset-2'
        : (baseConfig.customClass as { confirmButton: string }).confirmButton,
    },
  });
  return result.isConfirmed;
}

/** Lightweight corner toast for quick, non-blocking feedback. */
export function swalToast(title: string, icon: 'success' | 'error' | 'info' = 'success') {
  return Swal.fire({
    ...baseConfig,
    toast: true,
    position: 'top-end',
    icon,
    iconColor: icon === 'error' ? brand.error : brand.primary,
    title,
    showConfirmButton: false,
    timer: 2500,
    timerProgressBar: true,
    customClass: {
      popup: 'rounded-card !shadow-card-elevated',
      title: '!text-sm !font-medium',
    },
  });
}

export { Swal };
