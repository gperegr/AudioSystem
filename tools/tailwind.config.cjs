/* Tailwind is compiled ahead of time so the browser no longer runs the Play CDN compiler.
 * Rebuild styles/tailwind.css after adding or changing utility classes:
 *   npx tailwindcss@3.4.19 -c tools/tailwind.config.cjs -i tools/tailwind.input.css -o styles/tailwind.css --minify
 * The configuration matches the Play CDN defaults the app used before (default theme, preflight on). */
module.exports = {
    content: {
        relative: true,
        files: ['../index.html', '../src/**/*.js', '../assets/rooms/scenes.js'],
    },
    theme: { extend: {} },
    plugins: [],
};
