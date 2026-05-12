import type { Config } from "tailwindcss";

const config: Config = {
  content: [
    "./src/pages/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/components/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/app/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/lib/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      colors: {
        background: "var(--background)",
        foreground: "var(--foreground)",
        // Brand colors from .kiro/steering/ui-design-system.md
        primary: {
          DEFAULT: "#0D9488", // Teal 600
          light: "#14B8A6", // Teal 500
          dark: "#0F766E", // Teal 700
          foreground: "#FFFFFF",
        },
        secondary: {
          DEFAULT: "#F59E0B", // Amber 500
          light: "#FBBF24", // Amber 400
          dark: "#D97706", // Amber 600
        },
        // Semantic colors
        error: "#EF4444",
        success: "#22C55E",
        warning: "#F59E0B",
        info: "#3B82F6",
        // Surfaces
        surface: {
          DEFAULT: "#FFFFFF",
          variant: "#F3F4F6",
        },
        // Text
        "text-primary": "#111827",
        "text-secondary": "#6B7280",
        "text-tertiary": "#9CA3AF",
        // Borders
        border: "#E5E7EB",
        divider: "#F3F4F6",
      },
      fontFamily: {
        sans: ["Inter", "ui-sans-serif", "system-ui", "sans-serif"],
      },
      borderRadius: {
        card: "12px",
        btn: "8px",
        pill: "16px",
      },
      boxShadow: {
        card: "0 2px 8px rgba(0, 0, 0, 0.04)",
        "card-elevated": "0 4px 16px rgba(0, 0, 0, 0.08)",
      },
    },
  },
  plugins: [],
};
export default config;
