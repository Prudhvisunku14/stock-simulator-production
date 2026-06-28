// postcss.config.js  —  FIXED FOR PRODUCTION
// BUG FIXED: @tailwindcss/postcss is a Tailwind CSS v4 plugin.
// This project uses tailwindcss v3. Using the v4 postcss plugin with v3
// causes a build crash on Vercel. Removed it; standard v3 setup works fine.
module.exports = {
  plugins: {
    tailwindcss: {},
    autoprefixer: {},
  },
};
