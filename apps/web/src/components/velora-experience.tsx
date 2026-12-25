"use client";

import Image from "next/image";
import { AnimatePresence, motion, useReducedMotion } from "framer-motion";
import {
  ArrowDownRight,
  ArrowLeft,
  ArrowRight,
  ArrowUpRight,
  Camera,
  Check,
  Heart,
  Menu,
  Minus,
  Plus,
  ShoppingBag,
  X,
} from "lucide-react";
import gsap from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import Lenis from "lenis";
import {
  useCallback,
  useEffect,
  useRef,
  useState,
  type FormEvent,
} from "react";
import { products, veloraAssets, type Product } from "../data/velora";

type BagItem = {
  productId: string;
  quantity: number;
  size: string;
  color: string;
};

const currency = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  maximumFractionDigits: 0,
});

const isBagItem = (value: unknown): value is BagItem => {
  if (!value || typeof value !== "object") return false;
  const item = value as Record<string, unknown>;
  return (
    typeof item.productId === "string" &&
    products.some((product) => product.id === item.productId) &&
    Number.isInteger(item.quantity) &&
    Number(item.quantity) > 0 &&
    typeof item.size === "string" &&
    typeof item.color === "string"
  );
};

function Wordmark({ light = false }: { light?: boolean }) {
  return (
    <a
      href="#top"
      className={`wordmark${light ? " wordmark-light" : ""}`}
      aria-label="Velora, back to top"
    >
      VELORA<span className="wordmark-period">.</span>
    </a>
  );
}

function Header({
  itemCount,
  onOpenBag,
}: {
  itemCount: number;
  onOpenBag: () => void;
}) {
  const [menuOpen, setMenuOpen] = useState(false);
  const [scrolled, setScrolled] = useState(false);

  useEffect(() => {
    const updateHeader = () => setScrolled(window.scrollY > 24);
    updateHeader();
    window.addEventListener("scroll", updateHeader, { passive: true });
    return () => window.removeEventListener("scroll", updateHeader);
  }, []);

  const closeMenu = () => setMenuOpen(false);

  return (
    <header
      className={`site-header${scrolled || menuOpen ? " is-scrolled" : ""}`}
    >
      <div className="header-inner">
        <button
          type="button"
          className="icon-button mobile-menu-button"
          aria-label={menuOpen ? "Close menu" : "Open menu"}
          aria-expanded={menuOpen}
          onClick={() => setMenuOpen((open) => !open)}
        >
          {menuOpen ? <X size={20} /> : <Menu size={20} />}
        </button>
        <nav className="desktop-nav" aria-label="Main navigation">
          <a href="#collections">Collections</a>
          <a href="#story">Our world</a>
        </nav>
        <Wordmark light={!scrolled && !menuOpen} />
        <div className="header-actions">
          <a className="header-account" href="#newsletter">
            Journal
          </a>
          <button
            type="button"
            className="bag-button"
            onClick={onOpenBag}
            aria-label={`Open shopping bag, ${itemCount} items`}
          >
            <span className="bag-label">Bag</span>
            <span className="bag-count">
              {itemCount.toString().padStart(2, "0")}
            </span>
          </button>
        </div>
      </div>
      <AnimatePresence>
        {menuOpen && (
          <motion.nav
            className="mobile-nav"
            aria-label="Mobile navigation"
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.22 }}
          >
            <a href="#collections" onClick={closeMenu}>
              Collections <ArrowUpRight size={17} />
            </a>
            <a href="#products" onClick={closeMenu}>
              Shop the edit <ArrowUpRight size={17} />
            </a>
            <a href="#story" onClick={closeMenu}>
              Our world <ArrowUpRight size={17} />
            </a>
            <a href="#newsletter" onClick={closeMenu}>
              Journal <ArrowUpRight size={17} />
            </a>
          </motion.nav>
        )}
      </AnimatePresence>
    </header>
  );
}

function ProductCard({
  product,
  isWishlisted,
  onQuickView,
  onToggleWishlist,
}: {
  product: Product;
  isWishlisted: boolean;
  onQuickView: (product: Product) => void;
  onToggleWishlist: (id: string) => void;
}) {
  return (
    <article className="product-card">
      <div className="product-image-wrap">
        <button
          type="button"
          className="product-image-button"
          onClick={() => onQuickView(product)}
          aria-label={`Quick view ${product.name}`}
        >
          <Image
            src={product.image}
            alt={`${product.name}, ${product.category.toLowerCase()} from VELORA`}
            fill
            unoptimized
            sizes="(max-width: 700px) 85vw, (max-width: 1100px) 45vw, 25vw"
            className="product-image"
          />
        </button>
        <button
          type="button"
          className={`wishlist-button${isWishlisted ? " is-active" : ""}`}
          onClick={() => onToggleWishlist(product.id)}
          aria-label={
            isWishlisted
              ? `Remove ${product.name} from wishlist`
              : `Add ${product.name} to wishlist`
          }
          aria-pressed={isWishlisted}
        >
          <Heart size={17} fill={isWishlisted ? "currentColor" : "none"} />
        </button>
        <button
          type="button"
          className="quick-view-button"
          onClick={() => onQuickView(product)}
        >
          Quick view <ArrowUpRight size={15} />
        </button>
      </div>
      <div className="product-meta">
        <div>
          <p className="product-category">{product.category}</p>
          <h3>{product.name}</h3>
        </div>
        <p className="product-price">{currency.format(product.price)}</p>
      </div>
    </article>
  );
}

function trapDialogFocus(
  dialog: HTMLElement | null,
  event: KeyboardEvent,
  onClose: () => void,
) {
  if (event.key === "Escape") {
    onClose();
    return;
  }
  if (event.key !== "Tab" || !dialog) return;

  const focusable = Array.from(
    dialog.querySelectorAll<HTMLElement>(
      'a[href], button:not([disabled]), input:not([disabled]), [tabindex]:not([tabindex="-1"])',
    ),
  );
  const first = focusable[0];
  const last = focusable[focusable.length - 1];
  if (!first || !last) return;

  if (event.shiftKey && document.activeElement === first) {
    event.preventDefault();
    last.focus();
  } else if (!event.shiftKey && document.activeElement === last) {
    event.preventDefault();
    first.focus();
  }
}

function ProductDialog({
  product,
  color,
  size,
  quantity,
  onColorChange,
  onSizeChange,
  onQuantityChange,
  onClose,
  onAddToBag,
  reducedMotion,
}: {
  product: Product | null;
  color: string;
  size: string;
  quantity: number;
  onColorChange: (color: string) => void;
  onSizeChange: (size: string) => void;
  onQuantityChange: (quantity: number) => void;
  onClose: () => void;
  onAddToBag: () => void;
  reducedMotion: boolean;
}) {
  const dialogRef = useRef<HTMLElement>(null);

  useEffect(() => {
    if (!product) return;
    const previousFocus =
      document.activeElement instanceof HTMLElement
        ? document.activeElement
        : null;
    const focusFrame = window.requestAnimationFrame(() => {
      dialogRef.current?.querySelector<HTMLElement>(".dialog-close")?.focus();
    });
    const onKeyDown = (event: KeyboardEvent) => {
      trapDialogFocus(dialogRef.current, event, onClose);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => {
      window.cancelAnimationFrame(focusFrame);
      window.removeEventListener("keydown", onKeyDown);
      previousFocus?.focus();
    };
  }, [product, onClose]);

  return (
    <AnimatePresence>
      {product && (
        <motion.div
          className="modal-backdrop"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: reducedMotion ? 0 : 0.2 }}
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) onClose();
          }}
        >
          <motion.section
            ref={dialogRef}
            className="product-dialog"
            role="dialog"
            aria-modal="true"
            aria-labelledby="quick-view-title"
            initial={{ opacity: 0, y: 18 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 12 }}
            transition={{ duration: reducedMotion ? 0 : 0.28 }}
          >
            <button
              type="button"
              className="dialog-close"
              onClick={onClose}
              aria-label="Close quick view"
            >
              <X size={19} />
            </button>
            <div className="dialog-image">
              <Image
                src={product.image}
                alt={product.name}
                fill
                unoptimized
                sizes="(max-width: 720px) 100vw, 50vw"
              />
            </div>
            <div className="dialog-content">
              <p className="eyebrow">{product.category}</p>
              <h2 id="quick-view-title">{product.name}</h2>
              <p className="dialog-price">{currency.format(product.price)}</p>
              <p className="dialog-description">{product.description}</p>
              <fieldset className="option-fieldset">
                <legend>
                  Colour <span>{color}</span>
                </legend>
                <div className="color-options">
                  {product.colorOptions.map((option) => (
                    <button
                      type="button"
                      key={option.name}
                      className={`color-swatch${color === option.name ? " is-selected" : ""}`}
                      style={{ backgroundColor: option.value }}
                      aria-label={option.name}
                      aria-pressed={color === option.name}
                      onClick={() => onColorChange(option.name)}
                    />
                  ))}
                </div>
              </fieldset>
              <fieldset className="option-fieldset">
                <legend>
                  Size <span>{size}</span>
                </legend>
                <div className="size-options">
                  {product.sizes.map((option) => (
                    <button
                      type="button"
                      key={option}
                      className={`size-option${size === option ? " is-selected" : ""}`}
                      aria-pressed={size === option}
                      onClick={() => onSizeChange(option)}
                    >
                      {option}
                    </button>
                  ))}
                </div>
              </fieldset>
              <div className="dialog-actions">
                <div className="quantity-picker" aria-label="Quantity">
                  <button
                    type="button"
                    aria-label="Decrease quantity"
                    onClick={() => onQuantityChange(Math.max(1, quantity - 1))}
                  >
                    <Minus size={14} />
                  </button>
                  <span aria-live="polite">{quantity}</span>
                  <button
                    type="button"
                    aria-label="Increase quantity"
                    onClick={() => onQuantityChange(quantity + 1)}
                  >
                    <Plus size={14} />
                  </button>
                </div>
                <button
                  type="button"
                  className="button button-dark dialog-add"
                  onClick={onAddToBag}
                >
                  Add to bag <ArrowUpRight size={16} />
                </button>
              </div>
              <p className="dialog-note">
                Complimentary shipping on orders over $500
              </p>
            </div>
          </motion.section>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

function BagDrawer({
  isOpen,
  items,
  onClose,
  onRemove,
  onQuantityChange,
  reducedMotion,
}: {
  isOpen: boolean;
  items: BagItem[];
  onClose: () => void;
  onRemove: (item: BagItem) => void;
  onQuantityChange: (item: BagItem, quantity: number) => void;
  reducedMotion: boolean;
}) {
  const drawerRef = useRef<HTMLElement>(null);

  const subtotal = items.reduce((total, item) => {
    const product = products.find((entry) => entry.id === item.productId);
    return total + (product?.price ?? 0) * item.quantity;
  }, 0);

  useEffect(() => {
    if (!isOpen) return;
    const previousFocus =
      document.activeElement instanceof HTMLElement
        ? document.activeElement
        : null;
    const focusFrame = window.requestAnimationFrame(() => {
      drawerRef.current?.querySelector<HTMLElement>(".dialog-close")?.focus();
    });
    const onKeyDown = (event: KeyboardEvent) => {
      trapDialogFocus(drawerRef.current, event, onClose);
    };
    window.addEventListener("keydown", onKeyDown);
    return () => {
      window.cancelAnimationFrame(focusFrame);
      window.removeEventListener("keydown", onKeyDown);
      previousFocus?.focus();
    };
  }, [isOpen, onClose]);

  return (
    <AnimatePresence>
      {isOpen && (
        <motion.div
          className="drawer-backdrop"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: reducedMotion ? 0 : 0.22 }}
          onMouseDown={(event) => {
            if (event.target === event.currentTarget) onClose();
          }}
        >
          <motion.aside
            ref={drawerRef}
            className="bag-drawer"
            role="dialog"
            aria-modal="true"
            aria-labelledby="bag-title"
            initial={{ x: "100%" }}
            animate={{ x: 0 }}
            exit={{ x: "100%" }}
            transition={{
              duration: reducedMotion ? 0 : 0.32,
              ease: [0.22, 1, 0.36, 1],
            }}
          >
            <div className="drawer-heading">
              <div>
                <p className="eyebrow">A considered choice</p>
                <h2 id="bag-title">Your bag</h2>
              </div>
              <button
                type="button"
                className="dialog-close"
                onClick={onClose}
                aria-label="Close shopping bag"
              >
                <X size={19} />
              </button>
            </div>
            {items.length === 0 ? (
              <div className="bag-empty">
                <ShoppingBag size={26} strokeWidth={1.2} />
                <p>Your bag is taking a moment.</p>
                <span>Discover pieces made to stay.</span>
                <button type="button" className="text-link" onClick={onClose}>
                  Explore the collection <ArrowRight size={15} />
                </button>
              </div>
            ) : (
              <>
                <div className="bag-items">
                  {items.map((item) => {
                    const product = products.find(
                      (entry) => entry.id === item.productId,
                    );
                    if (!product) return null;
                    return (
                      <article
                        className="bag-item"
                        key={`${item.productId}-${item.color}-${item.size}`}
                      >
                        <div className="bag-item-image">
                          <Image
                            src={product.image}
                            alt=""
                            fill
                            unoptimized
                            sizes="88px"
                          />
                        </div>
                        <div className="bag-item-content">
                          <div className="bag-item-top">
                            <div>
                              <h3>{product.name}</h3>
                              <p>
                                {item.color} · {item.size}
                              </p>
                            </div>
                            <span>
                              {currency.format(product.price * item.quantity)}
                            </span>
                          </div>
                          <div className="bag-item-bottom">
                            <div className="quantity-picker quantity-small">
                              <button
                                type="button"
                                aria-label={`Decrease ${product.name} quantity`}
                                onClick={() =>
                                  onQuantityChange(item, item.quantity - 1)
                                }
                              >
                                <Minus size={12} />
                              </button>
                              <span>{item.quantity}</span>
                              <button
                                type="button"
                                aria-label={`Increase ${product.name} quantity`}
                                onClick={() =>
                                  onQuantityChange(item, item.quantity + 1)
                                }
                              >
                                <Plus size={12} />
                              </button>
                            </div>
                            <button
                              type="button"
                              className="remove-link"
                              onClick={() => onRemove(item)}
                            >
                              Remove
                            </button>
                          </div>
                        </div>
                      </article>
                    );
                  })}
                </div>
                <div className="bag-summary">
                  <div className="subtotal-row">
                    <span>Subtotal</span>
                    <strong>{currency.format(subtotal)}</strong>
                  </div>
                  <p>Shipping and taxes calculated at checkout.</p>
                  <button
                    type="button"
                    className="button button-dark checkout-button"
                    disabled
                    title="Checkout is not connected in this preview"
                  >
                    Checkout <ArrowUpRight size={16} />
                  </button>
                  <p className="checkout-note">
                    Checkout is not connected in this preview.
                  </p>
                </div>
              </>
            )}
          </motion.aside>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

export function VeloraExperience() {
  const rootRef = useRef<HTMLElement>(null);
  const collectionRailRef = useRef<HTMLDivElement>(null);
  const collectionSectionRef = useRef<HTMLElement>(null);
  const prefersReducedMotion = useReducedMotion() ?? false;
  const [introVisible, setIntroVisible] = useState(true);
  const [bag, setBag] = useState<BagItem[]>([]);
  const [bagReady, setBagReady] = useState(false);
  const [bagOpen, setBagOpen] = useState(false);
  const [quickViewProduct, setQuickViewProduct] = useState<Product | null>(
    null,
  );
  const [selectedColor, setSelectedColor] = useState("");
  const [selectedSize, setSelectedSize] = useState("");
  const [quantity, setQuantity] = useState(1);
  const [wishlisted, setWishlisted] = useState<string[]>([]);
  const [email, setEmail] = useState("");
  const [newsletterMessage, setNewsletterMessage] = useState("");

  useEffect(() => {
    const timeout = window.setTimeout(
      () => setIntroVisible(false),
      prefersReducedMotion ? 220 : 820,
    );
    return () => window.clearTimeout(timeout);
  }, [prefersReducedMotion]);

  useEffect(() => {
    const timeout = window.setTimeout(() => {
      try {
        const savedBag = window.localStorage.getItem("velora-bag");
        if (savedBag) {
          const parsed: unknown = JSON.parse(savedBag);
          if (Array.isArray(parsed)) {
            setBag(parsed.filter(isBagItem));
          }
        }
      } catch (error) {
        console.error("Unable to restore the VELORA shopping bag.", error);
      } finally {
        setBagReady(true);
      }
    }, 0);
    return () => window.clearTimeout(timeout);
  }, []);

  useEffect(() => {
    if (!bagReady) return;
    try {
      window.localStorage.setItem("velora-bag", JSON.stringify(bag));
    } catch (error) {
      console.error("Unable to save the VELORA shopping bag.", error);
    }
  }, [bag, bagReady]);

  useEffect(() => {
    if (prefersReducedMotion) return;

    gsap.registerPlugin(ScrollTrigger);
    const root = rootRef.current;
    if (!root) return;

    const lenis = new Lenis({ duration: 1.05, smoothWheel: true });
    const updateScrollTrigger = () => ScrollTrigger.update();
    const updateLenis = (time: number) => lenis.raf(time * 1000);
    lenis.on("scroll", updateScrollTrigger);
    gsap.ticker.add(updateLenis);
    gsap.ticker.lagSmoothing(0);

    const context = gsap.context(() => {
      gsap.from(".hero-copy > *", {
        y: 28,
        opacity: 0,
        duration: 1.1,
        stagger: 0.12,
        delay: 0.12,
        ease: "power3.out",
      });
      gsap.from(".hero-image", {
        scale: 1.08,
        duration: 1.8,
        ease: "power2.out",
      });

      gsap.utils.toArray<HTMLElement>(".reveal-up").forEach((element) => {
        gsap.from(element, {
          y: 34,
          opacity: 0,
          duration: 0.8,
          ease: "power2.out",
          scrollTrigger: {
            trigger: element,
            start: "top 88%",
            once: true,
          },
        });
      });

      const story = root.querySelector<HTMLElement>(".story-section");
      const storyImage = root.querySelector<HTMLElement>(".story-image");
      const storyTitle = root.querySelector<HTMLElement>(".story-title");
      if (story && storyImage && storyTitle) {
        const timeline = gsap.timeline({
          scrollTrigger: {
            trigger: story,
            start: "top top",
            end: "+=720",
            pin: story.querySelector(".story-stage"),
            scrub: 0.8,
            invalidateOnRefresh: true,
          },
        });
        timeline
          .fromTo(storyImage, { scale: 1.08 }, { scale: 1, ease: "none" })
          .fromTo(
            storyTitle,
            { yPercent: 18, opacity: 0.45 },
            { yPercent: 0, opacity: 1, ease: "none" },
            0,
          );
      }

      const gallery = collectionSectionRef.current;
      const rail = collectionRailRef.current;
      const media = gsap.matchMedia();
      if (gallery && rail) {
        media.add("(min-width: 900px)", () => {
          const distance = () =>
            Math.max(0, rail.scrollWidth - gallery.clientWidth + 96);
          gsap.to(rail, {
            x: () => -distance(),
            ease: "none",
            scrollTrigger: {
              trigger: gallery,
              start: "top top",
              end: () => `+=${distance()}`,
              pin: true,
              scrub: 0.8,
              invalidateOnRefresh: true,
            },
          });
        });
      }

      ScrollTrigger.refresh();
      return () => media.revert();
    }, root);

    return () => {
      context.revert();
      lenis.off("scroll", updateScrollTrigger);
      gsap.ticker.remove(updateLenis);
      lenis.destroy();
      gsap.ticker.lagSmoothing(500, 33);
    };
  }, [prefersReducedMotion]);

  const closeQuickView = useCallback(() => setQuickViewProduct(null), []);
  const closeBag = useCallback(() => setBagOpen(false), []);

  const openQuickView = (product: Product) => {
    setQuickViewProduct(product);
    setSelectedColor(product.colorOptions[0].name);
    setSelectedSize(product.sizes[0]);
    setQuantity(1);
  };

  const addToBag = () => {
    if (!quickViewProduct || !selectedSize || !selectedColor) return;
    const nextItem = {
      productId: quickViewProduct.id,
      size: selectedSize,
      color: selectedColor,
      quantity,
    };
    setBag((items) => {
      const existing = items.find(
        (item) =>
          item.productId === nextItem.productId &&
          item.size === nextItem.size &&
          item.color === nextItem.color,
      );
      if (!existing) return [...items, nextItem];
      return items.map((item) =>
        item === existing
          ? { ...item, quantity: item.quantity + nextItem.quantity }
          : item,
      );
    });
    setQuickViewProduct(null);
    setBagOpen(true);
  };

  const updateBagQuantity = (selected: BagItem, nextQuantity: number) => {
    if (nextQuantity < 1) {
      setBag((items) =>
        items.filter(
          (item) =>
            !(
              item.productId === selected.productId &&
              item.size === selected.size &&
              item.color === selected.color
            ),
        ),
      );
      return;
    }
    setBag((items) =>
      items.map((item) =>
        item.productId === selected.productId &&
        item.size === selected.size &&
        item.color === selected.color
          ? { ...item, quantity: nextQuantity }
          : item,
      ),
    );
  };

  const itemCount = bag.reduce((total, item) => total + item.quantity, 0);

  const scrollCollections = (direction: -1 | 1) => {
    const rail = collectionRailRef.current;
    if (!rail) return;
    if (window.matchMedia("(min-width: 900px)").matches) {
      window.scrollBy({
        top: window.innerHeight * 0.62 * direction,
        behavior: prefersReducedMotion ? "instant" : "smooth",
      });
      return;
    }
    rail.scrollBy({
      left: rail.clientWidth * 0.78 * direction,
      behavior: prefersReducedMotion ? "instant" : "smooth",
    });
  };

  const subscribe = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (!email.trim()) return;
    setNewsletterMessage(
      "Thank you for your interest. Email capture is not connected in this preview.",
    );
  };

  return (
    <main ref={rootRef} id="top" className="velora-site">
      <AnimatePresence>
        {introVisible && (
          <motion.div
            className="intro-screen"
            aria-label="VELORA"
            aria-hidden="true"
            initial={{ opacity: 1 }}
            exit={{ opacity: 0, transition: { duration: 0.45 } }}
          >
            <motion.div
              className="intro-wordmark"
              initial={{ opacity: 0, letterSpacing: "0.42em", y: 8 }}
              animate={{ opacity: 1, letterSpacing: "0.22em", y: 0 }}
              transition={{
                duration: prefersReducedMotion ? 0 : 0.65,
                ease: [0.22, 1, 0.36, 1],
              }}
            >
              VELORA
            </motion.div>
            <div className="intro-line" />
          </motion.div>
        )}
      </AnimatePresence>

      <Header itemCount={itemCount} onOpenBag={() => setBagOpen(true)} />

      <section className="hero-section" aria-labelledby="hero-heading">
        <Image
          src={veloraAssets.hero}
          alt="A fashion portrait in warm evening light"
          fill
          priority
          unoptimized
          sizes="100vw"
          className="hero-image"
        />
        <div className="hero-shade" />
        <div className="hero-copy">
          <p className="hero-kicker">A study in considered dressing</p>
          <h1 id="hero-heading">
            THE ART OF
            <br />
            BEING <em>TIMELESS.</em>
          </h1>
          <a href="#collections" className="button button-light">
            Discover the collection <ArrowUpRight size={16} />
          </a>
        </div>
        <div className="hero-bottom">
          <span>Designed for the in-between</span>
          <a href="#introduction" aria-label="Scroll to discover">
            <ArrowDownRight size={20} />
          </a>
          <span>01 — 04</span>
        </div>
        <span className="hero-side-note">VELORA / STUDIO 2026</span>
      </section>

      <section className="introduction-section" id="introduction">
        <div className="intro-index reveal-up">
          <span className="eyebrow">The VELORA point of view</span>
          <span className="section-index">01 / 04</span>
        </div>
        <p className="intro-statement reveal-up">
          Less, but <em>with feeling.</em>
          <br />
          Pieces that find their place
          <br />
          in your <em>own story.</em>
        </p>
        <div className="intro-foot reveal-up">
          <span className="fine-rule" />
          <p>
            Thoughtful forms. Natural textures.
            <br />A wardrobe made to move with you.
          </p>
        </div>
      </section>

      <section className="story-section" id="story">
        <div className="story-stage">
          <Image
            src={veloraAssets.story}
            alt="A quiet moment from the VELORA spring editorial"
            fill
            unoptimized
            sizes="100vw"
            className="story-image"
          />
          <div className="story-overlay" />
          <div className="story-copy">
            <p className="eyebrow">A wardrobe, reimagined</p>
            <h2 className="story-title">
              Made to
              <br />
              <em>become</em> yours.
            </h2>
            <p className="story-description">
              We believe the most beautiful things are the ones that stay.
              Considered silhouettes, honest materials, and room for your own
              interpretation.
            </p>
            <a href="#products" className="text-link story-link">
              Find your forever pieces <ArrowUpRight size={16} />
            </a>
          </div>
          <span className="story-caption">A life in soft focus — No. 01</span>
          <span className="story-coordinates">36° 08′ N / 115° 08′ W</span>
        </div>
      </section>

      <section
        className="collections-section"
        id="collections"
        ref={collectionSectionRef}
        aria-labelledby="collections-heading"
      >
        <div className="collections-heading">
          <div className="collections-title reveal-up">
            <p className="eyebrow">A world in chapters</p>
            <h2 id="collections-heading">
              The <em>collections.</em>
            </h2>
          </div>
          <div className="collection-controls">
            <span>01 — 04</span>
            <button
              type="button"
              className="round-control"
              onClick={() => scrollCollections(-1)}
              aria-label="Previous collection"
            >
              <ArrowLeft size={17} />
            </button>
            <button
              type="button"
              className="round-control"
              onClick={() => scrollCollections(1)}
              aria-label="Next collection"
            >
              <ArrowRight size={17} />
            </button>
          </div>
        </div>
        <div className="collection-viewport">
          <div className="collection-rail" ref={collectionRailRef}>
            {veloraAssets.collections.map((collection) => (
              <a
                className="collection-card"
                href="#products"
                key={collection.number}
              >
                <div className="collection-image-wrap">
                  <Image
                    src={collection.image}
                    alt={`${collection.name} fashion editorial`}
                    fill
                    unoptimized
                    sizes="(max-width: 700px) 82vw, 52vw"
                    className="collection-image"
                  />
                  <span className="collection-number">{collection.number}</span>
                  <span className="collection-arrow">
                    <ArrowUpRight size={19} />
                  </span>
                </div>
                <div className="collection-card-caption">
                  <div>
                    <span>{collection.season}</span>
                    <h3>{collection.name}</h3>
                  </div>
                  <span className="caption-arrow">
                    <ArrowUpRight size={16} />
                  </span>
                </div>
              </a>
            ))}
          </div>
        </div>
      </section>

      <section className="products-section" id="products">
        <div className="products-heading">
          <div className="reveal-up">
            <p className="eyebrow">The pieces we return to</p>
            <h2>
              Objects of <em>desire.</em>
            </h2>
          </div>
          <a href="#collections" className="text-link desktop-shop-link">
            View all pieces <ArrowUpRight size={16} />
          </a>
        </div>
        <div className="products-grid">
          {products.map((product) => (
            <ProductCard
              key={product.id}
              product={product}
              isWishlisted={wishlisted.includes(product.id)}
              onQuickView={openQuickView}
              onToggleWishlist={(id) =>
                setWishlisted((items) =>
                  items.includes(id)
                    ? items.filter((item) => item !== id)
                    : [...items, id],
                )
              }
            />
          ))}
        </div>
        <a
          href="#collections"
          className="button button-outline mobile-shop-link"
        >
          Explore all pieces <ArrowUpRight size={16} />
        </a>
      </section>

      <section className="manifesto-section">
        <div className="manifesto-topline">
          <span className="eyebrow">A note on getting dressed</span>
          <span className="section-index">02 / 04</span>
        </div>
        <p className="manifesto-copy reveal-up">
          Not more.
          <br />
          <em>More meaning.</em>
        </p>
        <div className="manifesto-bottom">
          <p>
            A quieter kind of confidence.
            <br />
            An invitation to choose with care.
          </p>
          <span>VELORA / EST. IN THE EVERYDAY</span>
        </div>
      </section>

      <section className="newsletter-section" id="newsletter">
        <div className="newsletter-copy reveal-up">
          <p className="eyebrow">Letters from VELORA</p>
          <h2>
            A little more
            <br />
            <em>room to breathe.</em>
          </h2>
          <p className="newsletter-description">
            Notes on the pieces, places and small rituals that stay with us.
          </p>
        </div>
        <form className="newsletter-form" onSubmit={subscribe}>
          <label htmlFor="newsletter-email">Your email address</label>
          <div className="newsletter-input-row">
            <input
              id="newsletter-email"
              type="email"
              name="email"
              autoComplete="email"
              placeholder="Enter your email address"
              value={email}
              onChange={(event) => {
                setEmail(event.target.value);
                setNewsletterMessage("");
              }}
              required
            />
            <button type="submit" aria-label="Join the VELORA journal">
              <ArrowUpRight size={19} />
            </button>
          </div>
          <p className="newsletter-privacy">
            A thoughtful note, every now and then. Never noise.
          </p>
          <AnimatePresence mode="wait">
            {newsletterMessage && (
              <motion.p
                className="newsletter-success"
                role="status"
                initial={{ opacity: 0, y: 5 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0 }}
                transition={{ duration: prefersReducedMotion ? 0 : 0.2 }}
              >
                <Check size={15} /> {newsletterMessage}
              </motion.p>
            )}
          </AnimatePresence>
        </form>
      </section>

      <footer className="site-footer">
        <div className="footer-main">
          <div className="footer-brand">
            <Wordmark />
            <p>
              Less, but with feeling.
              <br />
              Always.
            </p>
          </div>
          <div className="footer-column">
            <span className="eyebrow">Explore</span>
            <a href="#collections">Collections</a>
            <a href="#products">Shop the edit</a>
            <a href="#story">Our world</a>
          </div>
          <div className="footer-column">
            <span className="eyebrow">A note from us</span>
            <a href="#newsletter">The journal</a>
            <a href="#story">Our point of view</a>
            <a href="#top">Back to the beginning</a>
          </div>
          <a
            href="https://www.instagram.com/"
            target="_blank"
            rel="noreferrer"
            className="social-link"
            aria-label="Instagram"
          >
            <Camera size={18} />
            Instagram <ArrowUpRight size={14} />
          </a>
        </div>
        <div className="footer-bottom">
          <span>© 2026 VELORA STUDIO</span>
          <span>Made for the long way around.</span>
          <a href="#top">
            Back to the beginning <ArrowUpRight size={13} />
          </a>
        </div>
      </footer>

      <ProductDialog
        product={quickViewProduct}
        color={selectedColor}
        size={selectedSize}
        quantity={quantity}
        onColorChange={setSelectedColor}
        onSizeChange={setSelectedSize}
        onQuantityChange={setQuantity}
        onClose={closeQuickView}
        onAddToBag={addToBag}
        reducedMotion={prefersReducedMotion}
      />
      <BagDrawer
        isOpen={bagOpen}
        items={bag}
        onClose={closeBag}
        onRemove={(item) => updateBagQuantity(item, 0)}
        onQuantityChange={updateBagQuantity}
        reducedMotion={prefersReducedMotion}
      />
    </main>
  );
}
