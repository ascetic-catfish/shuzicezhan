import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}", "./lib/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        ink: "#191612",
        paper: "#f4efe5",
        porcelain: "#ebe4d6",
        bronze: "#a5612f",
        bronzeDark: "#7f4824",
        jade: "#5d7a6d",
        mist: "#b9b0a1",
      },
      fontFamily: {
        sans: ["PingFang SC", "Microsoft YaHei", "Noto Sans SC", "system-ui", "sans-serif"],
        display: ["Songti SC", "STSong", "SimSun", "serif"],
      },
      boxShadow: {
        soft: "0 24px 70px rgba(34, 27, 20, 0.12)",
        card: "0 10px 34px rgba(34, 27, 20, 0.08)",
      },
      animation: {
        float: "float 8s ease-in-out infinite",
        shimmer: "shimmer 2.2s linear infinite",
      },
      keyframes: {
        float: {
          "0%, 100%": { transform: "translateY(0px)" },
          "50%": { transform: "translateY(-8px)" },
        },
        shimmer: {
          "0%": { backgroundPosition: "-200% 0" },
          "100%": { backgroundPosition: "200% 0" },
        },
      },
    },
  },
  plugins: [],
};

export default config;
