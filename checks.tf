# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated.

# A community gallery is public: anyone can find and use its images. Warn so that it is a decision
# someone sees in the plan, not a side effect of copying an example.
check "community_gallery_is_public" {
  assert {
    condition     = try(var.sharing.permission, "") != "Community"
    error_message = "This gallery is shared as a Community gallery, so its images are public to every Azure user."
  }
}
