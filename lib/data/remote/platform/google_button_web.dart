// ignore: deprecated_member_use
import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

/// Tombol resmi Google; hasilnya datang lewat `authenticationEvents`.
Widget googleWebSignInButton() => web.renderButton(
      configuration: web.GSIButtonConfiguration(
        text: web.GSIButtonText.signinWith,
        shape: web.GSIButtonShape.pill,
        size: web.GSIButtonSize.large,
        locale: 'id',
      ),
    );
