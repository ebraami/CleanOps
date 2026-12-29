(function () {
  "use strict";

  // ------------------------------------------------------------------
  // Mobile Navigation Drawer
  // ------------------------------------------------------------------
  const drawer = document.querySelector("[data-drawer]");
  const backdrop = document.querySelector("[data-drawer-backdrop]");
  const openBtn = document.querySelector("[data-drawer-open]");
  const closeBtn = document.querySelector("[data-drawer-close]");

  function setDrawer(open) {
    if (!drawer || !backdrop) return;
    drawer.classList.toggle("open", open);
    backdrop.classList.toggle("open", open);
    drawer.setAttribute("aria-hidden", String(!open));
    if (openBtn) openBtn.setAttribute("aria-expanded", String(open));
    document.body.style.overflow = open ? "hidden" : "";
    if (open && closeBtn) closeBtn.focus();
    if (!open && openBtn) openBtn.focus();
  }

  if (openBtn) openBtn.addEventListener("click", () => setDrawer(true));
  if (closeBtn) closeBtn.addEventListener("click", () => setDrawer(false));
  if (backdrop) backdrop.addEventListener("click", () => setDrawer(false));
  if (drawer) {
    drawer.querySelectorAll("a").forEach((a) =>
      a.addEventListener("click", () => setDrawer(false))
    );
  }
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && drawer && drawer.classList.contains("open")) {
      setDrawer(false);
    }
  });

  // ------------------------------------------------------------------
  // Interactive Before / After Comparison Sliders
  // ------------------------------------------------------------------
  document.querySelectorAll("[data-ba-slider]").forEach((slider) => {
    const input = slider.querySelector(".ba-range");
    if (!input) return;
    const update = () => {
      slider.style.setProperty("--split", `${input.value}%`);
    };
    input.addEventListener("input", update);
    input.addEventListener("change", update);
    update();
  });

  // ------------------------------------------------------------------
  // Platform Role Showcase Tabs (Keyboard accessible)
  // ------------------------------------------------------------------
  const tabList = document.querySelector('[role="tablist"]');
  if (tabList) {
    const tabs = Array.from(tabList.querySelectorAll('[role="tab"]'));
    const panels = tabs
      .map((t) => document.getElementById(t.getAttribute("aria-controls")))
      .filter(Boolean);

    function activate(targetTab) {
      tabs.forEach((tab) => {
        const selected = tab === targetTab;
        tab.setAttribute("aria-selected", String(selected));
        tab.tabIndex = selected ? 0 : -1;
      });
      panels.forEach((panel) => {
        const show = panel.id === targetTab.getAttribute("aria-controls");
        panel.classList.toggle("active", show);
        panel.hidden = !show;
      });
    }

    tabs.forEach((tab, idx) => {
      tab.addEventListener("click", () => activate(tab));
      tab.addEventListener("keydown", (e) => {
        let next = null;
        if (e.key === "ArrowRight") next = tabs[(idx + 1) % tabs.length];
        if (e.key === "ArrowLeft") next = tabs[(idx - 1 + tabs.length) % tabs.length];
        if (e.key === "Home") next = tabs[0];
        if (e.key === "End") next = tabs[tabs.length - 1];
        if (next) {
          e.preventDefault();
          activate(next);
          next.focus();
        }
      });
    });
  }

  // ------------------------------------------------------------------
  // Copy File Integrity Checksum
  // ------------------------------------------------------------------
  document.querySelectorAll("[data-copy-target]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const target = document.getElementById(btn.dataset.copyTarget);
      if (!target) return;
      const text = target.textContent.trim();
      const orig = btn.textContent;
      try {
        await navigator.clipboard.writeText(text);
        btn.textContent = "Copied";
      } catch {
        const ta = document.createElement("textarea");
        ta.value = text;
        document.body.appendChild(ta);
        ta.select();
        document.execCommand("copy");
        document.body.removeChild(ta);
        btn.textContent = "Copied";
      }
      setTimeout(() => {
        btn.textContent = orig;
      }, 2000);
    });
  });

  // ------------------------------------------------------------------
  // FAQ Accordion
  // ------------------------------------------------------------------
  document.querySelectorAll(".faq-trigger").forEach((trigger) => {
    trigger.addEventListener("click", () => {
      const expanded = trigger.getAttribute("aria-expanded") === "true";
      const body = document.getElementById(trigger.getAttribute("aria-controls"));
      trigger.setAttribute("aria-expanded", String(!expanded));
      if (body) body.classList.toggle("open", !expanded);
    });
  });

  // ------------------------------------------------------------------
  // Contact Inquiry Form Validation & Submission Preview
  // ------------------------------------------------------------------
  const form = document.getElementById("contact-form");
  if (form) {
    const submitBtn = document.getElementById("contact-submit");
    const successBanner = document.getElementById("contact-success");
    const emailRe = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    function setFieldError(id, msg) {
      const el = document.getElementById(id);
      if (!el) return;
      const field = el.closest(".field");
      if (!field) return;
      const err = field.querySelector(".field-error");
      field.classList.toggle("has-error", Boolean(msg));
      if (err) err.textContent = msg || "";
      el.setAttribute("aria-invalid", msg ? "true" : "false");
    }

    ["contact-email", "contact-topic", "contact-message"].forEach((id) => {
      const el = document.getElementById(id);
      if (el) el.addEventListener("input", () => setFieldError(id, ""));
    });

    form.addEventListener("submit", (e) => {
      e.preventDefault();
      if (successBanner) successBanner.classList.add("hidden");

      const email = (document.getElementById("contact-email")?.value || "").trim();
      const topic = (document.getElementById("contact-topic")?.value || "").trim();
      const msg = (document.getElementById("contact-message")?.value || "").trim();

      let valid = true;
      if (!emailRe.test(email)) {
        setFieldError("contact-email", "Please enter a valid email address.");
        valid = false;
      } else {
        setFieldError("contact-email", "");
      }
      if (!topic) {
        setFieldError("contact-topic", "Please select an inquiry topic.");
        valid = false;
      } else {
        setFieldError("contact-topic", "");
      }
      if (msg.length < 10) {
        setFieldError("contact-message", "Please include at least 10 characters in your message.");
        valid = false;
      } else {
        setFieldError("contact-message", "");
      }
      if (!valid) return;

      const origText = submitBtn ? submitBtn.textContent : "Send Inquiry";
      if (submitBtn) {
        submitBtn.disabled = true;
        submitBtn.textContent = "Submitting…";
      }
      setTimeout(() => {
        if (submitBtn) {
          submitBtn.disabled = false;
          submitBtn.textContent = origText;
        }
        if (successBanner) {
          successBanner.classList.remove("hidden");
          successBanner.scrollIntoView({ behavior: "smooth", block: "nearest" });
        }
        form.reset();
      }, 650);
    });
  }

  // ------------------------------------------------------------------
  // Legal TOC Active Section Highlight
  // ------------------------------------------------------------------
  const tocLinks = Array.from(document.querySelectorAll(".toc-list a"));
  if (tocLinks.length && "IntersectionObserver" in window) {
    const sections = tocLinks
      .map((a) => document.querySelector(a.getAttribute("href")))
      .filter(Boolean);
    const observer = new IntersectionObserver(
      (entries) => {
        const visible = entries.find((entry) => entry.isIntersecting);
        if (!visible) return;
        tocLinks.forEach((a) => {
          a.classList.toggle("active", a.getAttribute("href") === `#${visible.target.id}`);
        });
      },
      { rootMargin: "-22% 0px -65% 0px", threshold: 0.05 }
    );
    sections.forEach((sec) => observer.observe(sec));
  }

  // ------------------------------------------------------------------
  // Scroll Progress Bar & Subtle Entrance Reveals (Reduced-motion safe)
  // ------------------------------------------------------------------
  const header = document.querySelector(".site-header");
  const prefersReduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (header) {
    const bar = document.createElement("div");
    bar.className = "scroll-progress";
    bar.setAttribute("aria-hidden", "true");
    header.appendChild(bar);
    let ticking = false;
    const updateProgress = () => {
      const max = document.documentElement.scrollHeight - window.innerHeight;
      const pct = max > 0 ? Math.min(1, Math.max(0, window.scrollY / max)) : 0;
      bar.style.transform = `scaleX(${pct})`;
      ticking = false;
    };
    window.addEventListener("scroll", () => {
      if (!ticking) {
        ticking = true;
        requestAnimationFrame(updateProgress);
      }
    }, { passive: true });
    updateProgress();
  }

  if (!prefersReduced && "IntersectionObserver" in window) {
    const targets = document.querySelectorAll(
      ".pillar-item, .step-card, .case-card, .section-head, .cta-panel, .grid-2 > .card, .grid-3 > .card"
    );
    targets.forEach((el, idx) => {
      el.classList.add("reveal-on-scroll");
      el.style.setProperty("--reveal-delay", `${(idx % 4) * 55}ms`);
    });
    const revObs = new IntersectionObserver(
      (entries, obs) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
            obs.unobserve(entry.target);
          }
        });
      },
      { rootMargin: "0px 0px -8% 0px", threshold: 0.08 }
    );
    targets.forEach((el) => revObs.observe(el));
  }

  // ------------------------------------------------------------------
  // Night / Dark Mode Toggle (Persisted, zero flash with inline head script)
  // ------------------------------------------------------------------
  document.querySelectorAll("[data-theme-toggle]").forEach((btn) => {
    const syncLabel = () => {
      const dark = document.documentElement.dataset.theme === "dark";
      btn.setAttribute("aria-pressed", String(dark));
      btn.setAttribute("aria-label", dark ? "Switch to light mode" : "Switch to night mode");
      btn.setAttribute("title", dark ? "Switch to light mode" : "Switch to night mode");
    };
    syncLabel();
    btn.addEventListener("click", () => {
      const next = document.documentElement.dataset.theme === "dark" ? "light" : "dark";
      document.documentElement.dataset.theme = next;
      try { localStorage.setItem("cleanops-theme", next); } catch {}
      document.querySelectorAll("[data-theme-toggle]").forEach((other) => {
        const dark = next === "dark";
        other.setAttribute("aria-pressed", String(dark));
        other.setAttribute("aria-label", dark ? "Switch to light mode" : "Switch to night mode");
        other.setAttribute("title", dark ? "Switch to light mode" : "Switch to night mode");
      });
    });
  });

  // ------------------------------------------------------------------
  // Sliding Pill Glider on Role Switcher
  // ------------------------------------------------------------------
  if (tabList) {
    const tabs = Array.from(tabList.querySelectorAll('[role="tab"]'));
    const glider = document.createElement("span");
    glider.className = "role-tab-glider";
    glider.setAttribute("aria-hidden", "true");
    tabList.prepend(glider);
    tabList.classList.add("has-glider");

    function positionGlider() {
      const active = tabs.find((t) => t.getAttribute("aria-selected") === "true") || tabs[0];
      if (!active) return;
      glider.style.width = `${active.offsetWidth}px`;
      glider.style.transform = `translateX(${active.offsetLeft - 6}px)`;
    }
    tabs.forEach((t) => {
      t.addEventListener("click", () => requestAnimationFrame(positionGlider));
      t.addEventListener("keydown", () => requestAnimationFrame(positionGlider));
    });
    window.addEventListener("resize", positionGlider);
    setTimeout(positionGlider, 40);
    if (document.fonts && document.fonts.ready) {
      document.fonts.ready.then(positionGlider);
    }
  }

  // ------------------------------------------------------------------
  // 3D Hero Tilt & Cursor-Reactive Spotlight Cards (Desktop pointer only)
  // ------------------------------------------------------------------
  const canHover = window.matchMedia("(hover: hover) and (pointer: fine)").matches;
  if (!prefersReduced && canHover) {
    const heroVisual = document.querySelector(".hero-tilt-inner");
    const heroSection = document.querySelector(".hero-exec");
    if (heroVisual && heroSection) {
      heroSection.addEventListener("mousemove", (e) => {
        const r = heroVisual.getBoundingClientRect();
        const cx = r.left + r.width / 2;
        const cy = r.top + r.height / 2;
        const rx = Math.max(-5, Math.min(5, -((e.clientY - cy) / 60)));
        const ry = Math.max(-5, Math.min(5, (e.clientX - cx) / 70));
        heroVisual.style.transform = `rotateX(${rx.toFixed(2)}deg) rotateY(${ry.toFixed(2)}deg)`;
      });
      heroSection.addEventListener("mouseleave", () => {
        heroVisual.style.transform = "rotateX(0deg) rotateY(0deg)";
      });
    }

    document
      .querySelectorAll(".pillar-item, .step-card, .case-card, .card-accent")
      .forEach((card) => {
        card.addEventListener("mousemove", (e) => {
          const rect = card.getBoundingClientRect();
          card.style.setProperty("--mx", `${e.clientX - rect.left}px`);
          card.style.setProperty("--my", `${e.clientY - rect.top}px`);
        });
      });
  }
})();
