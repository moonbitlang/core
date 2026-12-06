// Copyright 2026 International Digital Economy Academy
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

///|
/// Specify the trusted root when performing TLS certificate validation.
///
/// - `NoVerification`: disable certificate validation.
///   This destroys the whole purpose of using TLS and should only be used for testing purpose.
///
/// - `SystemRoot`: use the default trusted root of the system
///
/// - `CustomPemFile(name)`: use the certificates in the PEM file `name` exclusively as trusted root.
///   Useful for connecting to services whose certificates are issued by a private or self-signed root.
///   The file is decoded as strict RFC 7468 PEM (line-aligned `-----BEGIN CERTIFICATE-----` /
///   `-----END CERTIFICATE-----` blocks); any malformed PEM block or legacy RFC 1421 header block
///   causes loading to fail with `TlsError`.
pub(all) enum TrustedRoot {
  NoVerification
  SystemRoot
  CustomPemFile(String)
}
