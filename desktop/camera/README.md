# Camera: tap to focus, and the exposure

Camera (`omacam`) is OrchardLinux's (github.com/OrchardLinux/camera), and
tablets get it from the Orchard package repository, not from this one. One
patch against its commit 0d31e26, in Orchard's commit style, for a pull
request to OrchardLinux/camera (`git am desktop/camera/*.patch` in a Camera
checkout):

- `0001-Focus-where-the-picture-is-tapped-with-its-exposure-.patch`: a tap
  on the live picture focuses there (a square where the finger was;
  QCamera's custom focus point where the camera has one, and autofocus
  looking again), with a sun beside the square that slides the exposure up
  or down (exposure compensation, two stops either way, else the exposure
  time). A sun at the top shows the exposure while it is not the camera's
  own; a tap there puts it back. The touch is turned into a point on the
  camera's frame (`framePoint()`, mirrored, cropped and turned as the
  picture is shown), with a unit test (`touchOnTheFrame`).

What a camera can do is read once it streams (`QCamera::supportedFeatures`,
`isFocusModeSupported`), so the square and the sun show only where the
driver offers focus or exposure controls: a camera without them looks as
before. The orientation test passes (built against Qt 6.4 here); the rest
needs Qt 6.5 and was checked for syntax only, and none of it has run on an
iPad's camera yet.

Once merged upstream, Orchard's package follows Camera's main branch and
tablets get it with an ordinary update; no atomOS release is needed.
