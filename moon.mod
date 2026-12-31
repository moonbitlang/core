name = "moonbitlang/core"

version = "0.1.0"

readme = "README.md"

repository = "https://github.com/moonbitlang/core"

license = "Apache-2.0"

keywords = [ "core", "standard library" ]

// `-invalid_attribute` is temporary until a released compiler supports `#hint_return_multi_value`.

warnings = "+test_unqualified_package+unqualified_local_using+missing_doc+unnecessary_view_op+unnecessary_annotation+prefer_fixed_array+prefer_readonly_array-implicit_use_builtin+implicit_impl_as_method-invalid_attribute"
