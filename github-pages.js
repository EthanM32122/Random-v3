(function () {
  var prefix = "/Random-v3/";
  var isPagesDemo = window.location.hostname === "ethanm32122.github.io" ||
    window.location.pathname.startsWith(prefix);

  if (!isPagesDemo) return;

  if (window.Notification) {
    Object.defineProperty(window.Notification, "permission", {
      configurable: true,
      value: "denied"
    });
  }

  function rebase(value) {
    if (typeof value !== "string" || !value.startsWith("/") || value.startsWith("//")) return value;
    if (value === prefix.slice(0, -1) || value.startsWith(prefix)) return value;
    return prefix.slice(0, -1) + value;
  }

  function jsonResponse(body, status) {
    return new Response(JSON.stringify(body), {
      status: status || 200,
      headers: { "Content-Type": "application/json; charset=utf-8" }
    });
  }

  var originalFetch = window.fetch.bind(window);
  window.fetch = function (input, init) {
    var rawUrl = input instanceof Request ? input.url : input;
    var url = new URL(rawUrl, window.location.href);

    if (url.origin === window.location.origin) {
      if (url.pathname === "/api") return Promise.resolve(jsonResponse({ ok: true, name: "Blacket static demo" }));
      if (url.pathname.startsWith("/api/data/") || url.pathname === "/data/emojis.json") {
        return Promise.resolve(jsonResponse([]));
      }
      if (url.pathname === "/api/users/me") {
        return Promise.resolve(jsonResponse({ message: "Not logged in" }, 401));
      }
      if (url.pathname.startsWith("/api/")) {
        return Promise.resolve(jsonResponse({
          message: "This GitHub Pages demo has no backend. Run the local server for accounts and multiplayer."
        }, 503));
      }
      url.pathname = rebase(url.pathname);
    }

    var request = input instanceof Request ? new Request(url.href, input) : url.href;
    return originalFetch(request, init);
  };

  var originalSetAttribute = Element.prototype.setAttribute;
  Element.prototype.setAttribute = function (name, value) {
    var attribute = name.toLowerCase();
    if (attribute === "src" || attribute === "href" || attribute === "poster") {
      value = rebase(value);
    } else if (attribute === "style") {
      value = value.replace(/url\((['"]?)(\/[^)'"]+)\1\)/g, function (match, quote, path) {
        return "url(" + quote + rebase(path) + quote + ")";
      });
    }
    return originalSetAttribute.call(this, name, value);
  };

  [
    [window.HTMLImageElement, "src"],
    [window.HTMLMediaElement, "src"],
    [window.HTMLSourceElement, "src"],
    [window.HTMLLinkElement, "href"],
    [window.HTMLScriptElement, "src"]
  ].forEach(function (entry) {
    var type = entry[0];
    var property = entry[1];
    if (!type) return;
    var descriptor = Object.getOwnPropertyDescriptor(type.prototype, property);
    if (!descriptor || !descriptor.set) return;
    Object.defineProperty(type.prototype, property, {
      configurable: descriptor.configurable,
      enumerable: descriptor.enumerable,
      get: descriptor.get,
      set: function (value) {
        descriptor.set.call(this, rebase(value));
      }
    });
  });

  var originalSetProperty = CSSStyleDeclaration.prototype.setProperty;
  CSSStyleDeclaration.prototype.setProperty = function (name, value, priority) {
    if (typeof value === "string") {
      value = value.replace(/url\((['"]?)(\/[^)'"]+)\1\)/g, function (match, quote, path) {
        return "url(" + quote + rebase(path) + quote + ")";
      });
    }
    return originalSetProperty.call(this, name, value, priority);
  };
})();
