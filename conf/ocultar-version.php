<?php
/*
 * Plugin Name: Ocultar información de WordPress
 * Description: Quita la versión de WordPress y oculta los usuarios a quien no ha iniciado sesión.
 */

// Quito la etiqueta "generator" que dice qué versión de WordPress uso (en las páginas y en el RSS)
remove_action('wp_head', 'wp_generator');
add_filter('the_generator', '__return_empty_string');

// Quito el "?ver=" de los CSS y JS cuando es la versión de WordPress
function adrian_quitar_version($src) {
    if (strpos($src, 'ver=' . get_bloginfo('version')) !== false) {
        $src = remove_query_arg('ver', $src);
    }
    return $src;
}
add_filter('style_loader_src', 'adrian_quitar_version', 9999);
add_filter('script_loader_src', 'adrian_quitar_version', 9999);

// La API de WordPress enseña la lista de usuarios a cualquiera.
// La oculto solo a quien no ha iniciado sesión, para no romper el editor de entradas.
function adrian_ocultar_usuarios_api($endpoints) {
    if (!is_user_logged_in()) {
        unset($endpoints['/wp/v2/users']);
        unset($endpoints['/wp/v2/users/(?P<id>[\d]+)']);
    }
    return $endpoints;
}
add_filter('rest_endpoints', 'adrian_ocultar_usuarios_api');

// Quito los usuarios del sitemap (wp-sitemap-users-1.xml)
function adrian_quitar_usuarios_sitemap($provider, $name) {
    if ($name === 'users') {
        return false;
    }
    return $provider;
}
add_filter('wp_sitemaps_add_provider', 'adrian_quitar_usuarios_sitemap', 10, 2);
