import 'package:flutter/foundation.dart';

import 'package:brook_state/brook_state.dart';

import 'brook_page.dart';
import 'nav_request.dart';
import 'route_match.dart';

/// The registered pages, matched by path segment.
///
/// Built once from the app's pages: children are flattened to their full
/// path and get their parents' bindings and redirects. Navigation never
/// changes it; `Brook.to(() => Page())` pages aren't added to it.
///
/// Segments are matched by priority, whatever the order the pages were
/// registered in: a static segment (`/settings`) beats a parameter (`/:id`),
/// which beats a wildcard (`/*rest`). Patterns:
///
/// * `/user/:id` - one segment, as `id`
/// * `/user/:id?` - with or without that segment
/// * `/files/*path` - one or more remaining segments, joined with `/`, as
///   `path` (`*` alone stores nothing)
///
/// A trailing slash doesn't matter, case does. When two pages have the
/// same pattern, the first one wins.
class RouteTable {
  RouteTable(Iterable<BrookPage> pages) {
    for (final page in pages) {
      _flatten(page, null, const [], const []);
    }
    routes = List.unmodifiable(_routes);
  }

  final _root = _Node();
  final _routes = <BrookPage>[];

  /// Every registered page, children flattened to their full paths.
  late final List<BrookPage> routes;

  /// Whether a page is registered with exactly this [pattern].
  bool contains(String pattern) =>
      routes.any((p) => p.name == pattern || p.name == _trim(pattern));

  /// The page registered with this [pattern], if any.
  BrookPage? operator [](String pattern) {
    final name = _trim(pattern);
    for (final p in routes) {
      if (p.name == name) return p;
    }
    return null;
  }

  /// Matches [location] (a path, optionally with a query; a full URL's
  /// scheme and host are ignored).
  ///
  /// One that cannot be decoded (`/item?q=%FF`) is unknown; its bad part is
  /// then taken literally, so reading the match's [RouteMatch.uri] is safe.
  RouteMatch match(String location) {
    final parsed = Uri.tryParse(location);
    if (parsed == null) {
      return RouteMatch.unknown(Uri(path: '/${Uri.encodeComponent(location)}'));
    }
    final path = parsed.path.isEmpty ? '/' : parsed.path;
    final query = parsed.query.isEmpty ? null : parsed.query;
    final uri = Uri(path: path, query: query);
    final pathDecodes = _decodes(() => uri.pathSegments);
    final queryDecodes = _decodes(() => uri.queryParametersAll);
    if (!pathDecodes || !queryDecodes) {
      return RouteMatch.unknown(
        Uri(
          path: pathDecodes ? path : path.replaceAll('%', '%25'),
          query: queryDecodes ? query : query?.replaceAll('%', '%25'),
        ),
      );
    }
    return _match(uri);
  }

  /// Whether the path and query of [location] can be decoded.
  static bool isWellFormed(String location) {
    final uri = Uri.tryParse(location);
    return uri != null &&
        _decodes(() => uri.pathSegments) &&
        _decodes(() => uri.queryParametersAll);
  }

  static bool _decodes(Object Function() read) {
    try {
      read();
      return true;
    } on FormatException {
      return false; // not UTF-8
    } on ArgumentError {
      return false; // not a percent encoding
    }
  }

  RouteMatch _match(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final encoded = uri.path.split('/').where((s) => s.isNotEmpty).toList();
    final path = <_Node>[];
    if (!_walk(_root, segments, 0, path)) return RouteMatch.unknown(uri);
    final params = _params(path.last.pattern!, segments);

    final branch = <BrookPage>[];
    final patterns = <String>[];
    final paths = <String>[];
    for (final node in path) {
      final page = node.page;
      if (page == null) continue;
      final depth = node.wildcard ? segments.length : node.depth;
      final address = '/${encoded.take(depth).join('/')}';
      patterns.add(page.name);
      paths.add(address);
      branch.add(
        page.copyWith(
          name: '/${segments.take(depth).join('/')}',
          // The key an entry opened at this address has (see NavEntry).
          key: ValueKey(address),
          parameters: {...?page.parameters, ...uri.queryParameters, ...params},
        ),
      );
    }
    return RouteMatch(
      uri: uri,
      branch: branch,
      patterns: patterns,
      paths: paths,
      pathParameters: params,
      redirects: path.last.redirects,
    );
  }

  /// The children declared on the page registered as [pattern], as written
  /// (not flattened).
  List<BrookPage> childrenOf(String pattern) => this[pattern]?.children ?? [];

  bool _walk(_Node node, List<String> segments, int i, List<_Node> path) {
    path.add(node);
    if (node.wildcard || i == segments.length) {
      if (node.page != null) return true;
      path.removeLast();
      return false;
    }
    final static = node.statics[segments[i]];
    if (static != null && _walk(static, segments, i + 1, path)) return true;
    final param = node.param;
    if (param != null && _walk(param, segments, i + 1, path)) return true;
    final wild = node.wildcardChild;
    if (wild != null && _walk(wild, segments, i + 1, path)) return true;
    path.removeLast();
    return false;
  }

  static Map<String, String> _params(
    List<String> pattern,
    List<String> segments,
  ) {
    final params = <String, String>{};
    for (var k = 0; k < pattern.length && k < segments.length; k++) {
      final p = pattern[k];
      if (p.startsWith(':') && p.length > 1) {
        params[p.substring(1)] = segments[k];
      } else if (p.startsWith('*')) {
        if (p.length > 1) params[p.substring(1)] = segments.skip(k).join('/');
        break;
      }
    }
    return params;
  }

  void _flatten(
    BrookPage page,
    String? parentPath,
    List<BrookRedirect> redirects,
    List<Binding> bindings,
  ) {
    final name = parentPath == null || !page.inheritParentPath
        ? page.name
        : _trim('$parentPath${page.name}'.replaceAll('//', '/'));
    final ownBindings = [
      if (page.binding != null) page.binding!,
      ...page.bindings,
    ];
    final resolved = parentPath == null
        ? page
        : page.copyWith(
            name: name,
            key: ValueKey(name),
            bindings: [...page.bindings, ...bindings],
          );
    final chain = [...redirects, ?page.redirect];
    _add(resolved, chain);
    for (final child in page.children) {
      _flatten(child, name, chain, [...ownBindings, ...bindings]);
    }
  }

  void _add(BrookPage page, List<BrookRedirect> redirects) {
    _routes.add(page);
    final segments = _trim(page.name).split('/').where((s) => s.isNotEmpty);
    var variants = [<String>[]];
    for (final s in segments) {
      if (s.startsWith(':') && s.endsWith('?')) {
        final required = s.substring(0, s.length - 1);
        variants = [
          for (final v in variants) ...[
            v,
            [...v, required],
          ],
        ];
      } else {
        for (final v in variants) {
          v.add(s);
        }
      }
    }
    for (final v in variants) {
      _insert(v, page, redirects);
    }
  }

  void _insert(
    List<String> segments,
    BrookPage page,
    List<BrookRedirect> redirects,
  ) {
    var node = _root;
    for (final s in segments) {
      if (node.wildcard) break; // nothing can follow a wildcard
      if (s.startsWith(':') && s.length > 1) {
        // Patterns naming this position differently share the node; the
        // names come from the matched page's own pattern.
        node = node.param ??= _Node(depth: node.depth + 1);
      } else if (s.startsWith('*')) {
        node = node.wildcardChild ??= _Node(
          depth: node.depth + 1,
          wildcard: true,
        );
      } else {
        node = node.statics.putIfAbsent(s, () => _Node(depth: node.depth + 1));
      }
    }
    if (node.page == null) {
      node.page = page;
      node.pattern = segments;
      node.redirects = redirects;
    }
  }

  static String _trim(String path) => path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
}

class _Node {
  _Node({this.depth = 0, this.wildcard = false});

  final int depth;
  final bool wildcard;
  final statics = <String, _Node>{};
  _Node? param;
  _Node? wildcardChild;
  BrookPage? page;
  List<String>? pattern;
  List<BrookRedirect> redirects = const [];
}
