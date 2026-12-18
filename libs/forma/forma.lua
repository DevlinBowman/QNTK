-- Standard distributions expose the complete API. Smaller builds select
-- their own entry point while sharing the same module implementations.
return require("forma.profile")("full")
