# VELORA web experience

The web app is the VELORA editorial storefront, built on the repository's
existing Next.js App Router, React, TypeScript, and Tailwind CSS setup.

## Run locally

From the monorepo root:

```powershell
pnpm --dir apps/web dev
```

Open [http://localhost:3000](http://localhost:3000). Install workspace
dependencies first with `pnpm install` if this is a fresh checkout.

## Experience and structure

- `src/app/page.tsx` renders the storefront.
- `src/app/globals.css` contains the responsive design system and layout.
- `src/components/velora-experience.tsx` contains the interactive storefront,
  cart, quick view, newsletter state, and GSAP/Lenis motion setup.
- `src/data/velora.ts` is the central catalog and editorial image configuration.

The shopping bag is a frontend-only preview persisted in `localStorage`.
Checkout is intentionally disabled, and newsletter addresses are not submitted
to a service.

## Brand assets

No VELORA Figma export or original brand asset was present in the web app when
this experience was created. The text wordmark is in the `Wordmark` component
in `src/components/velora-experience.tsx`. Replace it with the approved logo
asset there when available. Update the image URLs in `src/data/velora.ts` with
approved, locally hosted editorial photography. Color and type tokens are
defined at the top of `src/app/globals.css` and can be aligned with the
official identity once its source files are provided.

## Checks

```powershell
pnpm --dir apps/web lint
pnpm --dir apps/web build
```
