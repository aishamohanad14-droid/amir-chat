export type Product = {
  id: string;
  name: string;
  category: string;
  price: number;
  image: string;
  colorOptions: { name: string; value: string }[];
  sizes: string[];
  description: string;
};

const image = (id: string, width = 1400) =>
  `https://images.unsplash.com/${id}?auto=format&fit=crop&w=${width}&q=85`;

export const veloraAssets = {
  hero: image("photo-1539109136881-3be0616acf4b", 2200),
  story: image("photo-1529139574466-a303027c1d8b", 1800),
  collections: [
    {
      name: "The Sculpted Edit",
      season: "Collection 01 — 2026",
      image: image("photo-1483985988355-763728e1935b", 1500),
      number: "01",
    },
    {
      name: "Quiet Form",
      season: "Collection 02 — 2026",
      image: image("photo-1525507119028-ed4c629a60a3", 1500),
      number: "02",
    },
    {
      name: "After Hours",
      season: "Collection 03 — 2026",
      image: image("photo-1515886657613-9f3515b0c78f", 1500),
      number: "03",
    },
    {
      name: "Objects of Ease",
      season: "Collection 04 — 2026",
      image: image("photo-1534528741775-53994a69daeb", 1500),
      number: "04",
    },
  ],
};

export const products: Product[] = [
  {
    id: "sienna-coat",
    name: "Sienna wool coat",
    category: "Outerwear",
    price: 640,
    image: image("photo-1591047139829-d91aecb6caea", 1000),
    colorOptions: [
      { name: "Oat", value: "#cfc3ad" },
      { name: "Ink", value: "#282725" },
    ],
    sizes: ["XS", "S", "M", "L"],
    description:
      "A softly structured silhouette in responsibly sourced Italian wool, designed to be worn for years.",
  },
  {
    id: "form-knit",
    name: "Form ribbed knit",
    category: "Knitwear",
    price: 285,
    image: image("photo-1618354691373-d851c5c3a990", 1000),
    colorOptions: [
      { name: "Ivory", value: "#e6dfd1" },
      { name: "Cocoa", value: "#6d5142" },
    ],
    sizes: ["XS", "S", "M", "L"],
    description:
      "A considered everyday layer, made from a fine merino blend with a clean, close fit.",
  },
  {
    id: "mira-dress",
    name: "Mira column dress",
    category: "Dresses",
    price: 420,
    image: image("photo-1595777457583-95e059d581b8", 1000),
    colorOptions: [
      { name: "Sand", value: "#bca78d" },
      { name: "Black", value: "#252422" },
    ],
    sizes: ["XS", "S", "M", "L"],
    description:
      "Fluid lines and a quietly sculptural neckline define this effortless, floor-skimming dress.",
  },
  {
    id: "arc-shirt",
    name: "Arc cotton shirt",
    category: "Shirting",
    price: 260,
    image: image("photo-1598033129183-c4f50c736f10", 1000),
    colorOptions: [
      { name: "Chalk", value: "#e7e2d9" },
      { name: "Sky", value: "#9eacb4" },
    ],
    sizes: ["XS", "S", "M", "L"],
    description:
      "Cut from crisp organic cotton, this relaxed shirt brings a little ease to the everyday.",
  },
];
