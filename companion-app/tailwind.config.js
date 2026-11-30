export default {
  content: ["./index.html", "./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      fontFamily: {
        sans: [
          '"Segoe UI Variable"',
          '"Segoe UI"',
          '"Microsoft JhengHei UI"',
          '"PingFang TC"',
          '"Noto Sans TC"',
          "system-ui",
          "sans-serif",
        ],
      },
      colors: {
        bg: "var(--m3-surface)",
        rail: "var(--m3-rail)",
        card: "var(--m3-card)",
        panel: "var(--m3-card-elev)",
        accent: "var(--m3-accent)",
        pink: "#ff6b9d",
      },
    },
  },
  plugins: [],
};
