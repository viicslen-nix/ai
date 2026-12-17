---
name: make-printable
description: Take a 3D model from request to a checked, printable STL/3MF with the build123d, Loupe and ComfyUI MCP servers. Use when designing a part or object for a 3D printer, generating an organic model, or exporting or checking a mesh before slicing.
---

# Make a model printable

A model is **printable** when Loupe passes it at the printer's minimum wall, and
renders from every side show nothing loose, hanging or stuck in a hole. A valid
solid alone does not mean printable: a strut that ends in the air beside its host
still fuses into one valid solid and passes `validate()` and Loupe.

## 1. Pin down the print

Settle the printer before modelling, since it sets every limit after:

- **FDM**: walls at least two nozzle widths (0.8 mm for a 0.4 mm nozzle),
  overhangs under about 45° or supported, holes and gaps no finer than 0.4 mm.
- **Resin**: walls from about 0.4–0.5 mm, details down to about 0.2 mm.

The completion criterion is a `min_wall` value for Loupe and a scale. When the
request's real-size features fall below the printer's limits, ask whether to scale
the model up or target another printer.

## 2. Build

Pick the route by what is asked:

- **Dimensioned or functional part**: build123d, following `b123d-modeling`.
  Changing an existing model follows `b123d-edit`. A solid that fails `validate()`
  follows `b123d-repair`.
- **Organic shape** (figure, sculpture): the `comfyui` tools generate a mesh when
  that server is present; it needs its models in ComfyUI first. Import the mesh with
  `import_cad_file` and take it through steps 3–5 like any other.

Whatever the route, assemble in this order:

1. **Fuse** every additive body.
2. **Cut** every hole, seat, slot and clearance from the fused whole.
3. **Place** inserted parts (stones, magnets, nuts, inserts) last.

Cutting after fusing leaves every hole clean, including where a later body would
have reached into it.

## 3. Seat every join

Every member that ends on another body (strut, rib, boss, claw, pin, arm) is
**seated**: its whole end face lies inside the host. Check it in code rather than by
eye, sampling a few points around each end face:

```python
def unseated(host, plane, half_w, half_h):
    pts = [(x, y) for x in (-half_w, 0, half_w) for y in (-half_h, 0, half_h)]
    return [p for p in pts if not host.is_inside(plane.from_local_coords(Vector(*p, 0)))]
```

Done when every end returns an empty list. Sink an unseated end deeper, or move it
toward the host's centre.

Overlap joins by at least 0.05 mm. Bodies that only touch (a sphere the same
radius as the rod it caps, a face flush with another, a tangent contact) mesh into
non-manifold edges, so make the joining body slightly larger or push it further in.

## 4. Export through Mesher

```python
m = Mesher()
m.add_shape(part, linear_deflection=0.01, angular_deflection=0.1)
m.write("part.stl")  # or part.3mf
```

`Mesher` shares vertices between faces, so a valid solid gives a watertight mesh.
`export_stl()` and the server's `export()` tool can leave sub-micron gaps that Loupe
then reports as NOT WATERTIGHT on a perfectly valid solid. Use `export()` for STEP.

## 5. Gate with Loupe

Run `loupe` `check` on the exported file with the `min_wall` from step 1, plus
`interference_max` when the print has several parts. Only PASS counts. On FAIL,
fix the model and re-export it.

## 6. Look from every side

Render at least four views: both isometric sides, from below, and from the side
(`render_view` direction presets with `azimuth`/`elevation`, or Loupe's `sheet`
with `views`). In each view, look for an end that stops short of its host, a stub
showing inside a hole, and a gap that should be closed. Any of them sends you back
to step 3.

A slow `render_view` may report a timeout and still write its image; read the file
at `save_to` before rendering again.

## 7. Hand over

Report the files (STL/3MF to print, STEP to edit), the regenerating script, the
printer and `min_wall` you assumed, and the Loupe verdict, and show the renders.
