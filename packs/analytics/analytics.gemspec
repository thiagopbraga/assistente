Gem::Specification.new do |spec|
  spec.name          = "analytics"
  spec.version       = "0.1.0"
  spec.authors       = [ "Thiago" ]
  spec.summary       = "Módulo analytics do assistente de aulas"
  spec.files         = Dir["{app,config,db,lib}/**/*"]
  spec.require_paths = [ "lib" ]

  spec.add_dependency "rails", ">= 8.0"
end
