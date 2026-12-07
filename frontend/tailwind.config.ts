import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./app/**/*.{ts,tsx}", "./components/**/*.{ts,tsx}", "./lib/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        ink: "#171512",
        paper: "#f4efe5",
        porcelain: "#ece5d8",
        bronze: "#b06c3c",
        bronzeDark: "#84502f",
        jade: "#617f72",
        mist: "#b9b0a1",
      },
      fontFamily: {
        sans: ["PingFang SC", "Microsoft YaHei", "Noto Sans SC", "system-ui", "sans-serif"],
        display: ["Songti SC", "STSong", "SimSun", "serif"],
      },
      boxShadow: {
        soft: "0 20px 60px rgba(34, 27, 20, 0.10)",
        card: "0 8px 30px rgba(34, 27, 20, 0.08)",
      },
      animation: {
        float: "float 7s ease-in-out infinite",
        shimmer: "shimmer 2.2s linear infinite",
      },
      keyframes: {
        float: {
          "0%, 100%": { transform: "translateY(0px)" },
          "50%": { transform: "translateY(-12px)" },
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
