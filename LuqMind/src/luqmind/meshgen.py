import math

def _merge(target_vertices, target_faces, vertices, faces, offset=(0, 0, 0)):
    start = len(target_vertices)
    target_vertices.extend([[v[0] + offset[0], v[1] + offset[1], v[2] + offset[2]] for v in vertices])
    target_faces.extend([[start + index for index in face] for face in faces])

def _uv_sphere(radius=1.0, segments=32, rings=20):
    vertices = []
    faces = []
    for ring in range(rings + 1):
        phi = math.pi * ring / rings
        for segment in range(segments):
            theta = 2 * math.pi * segment / segments
            vertices.append([radius * math.sin(phi) * math.cos(theta), radius * math.cos(phi), radius * math.sin(phi) * math.sin(theta)])
    for ring in range(rings):
        for segment in range(segments):
            a = ring * segments + segment
            b = ring * segments + (segment + 1) % segments
            c = (ring + 1) * segments + (segment + 1) % segments
            d = (ring + 1) * segments + segment
            if ring > 0:
                faces.append([a, b, d])
            if ring < rings - 1:
                faces.append([b, c, d])
    return vertices, faces

def _cylinder(radius=1.0, height=2.0, segments=32, top_radius=None):
    top_radius = radius if top_radius is None else top_radius
    vertices = []
    for y, r in [(-height / 2, radius), (height / 2, top_radius)]:
        for index in range(segments):
            angle = 2 * math.pi * index / segments
            vertices.append([r * math.cos(angle), y, r * math.sin(angle)])
    faces = []
    faces.append(list(reversed(range(segments))))
    faces.append(list(range(segments, segments * 2)))
    for index in range(segments):
        nxt = (index + 1) % segments
        faces.append([index, nxt, segments + nxt, segments + index])
    return vertices, faces

def generate_polygon_mesh(prompt, preset=None):
    text = (str(preset or "") + " " + str(prompt or "")).lower()
    if any(word in text for word in ("sphere", "orb", "ball", "planet")):
        vertices, faces = _uv_sphere(1.0, 40, 24)
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.18, 0.48, 0.82], "roughness": 0.24, "metallic": 0.12}
    if any(word in text for word in ("barrel", "cylinder", "tank", "pipe")):
        vertices, faces = _cylinder(0.85, 2.0, 48, 0.72)
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.25, 0.29, 0.34], "roughness": 0.38, "metallic": 0.72}
    if any(word in text for word in ("crystal", "gem", "diamond")):
        vertices = []
        for y, radius, twist in [(-1.0, 0.65, 0.0), (-0.25, 1.0, 0.16), (0.45, 0.58, 0.0)]:
            for index in range(10):
                angle = 2 * math.pi * index / 10 + twist
                vertices.append([radius * math.cos(angle), y, radius * math.sin(angle)])
        vertices.append([0, 1.65, 0])
        faces = []
        for index in range(10):
            nxt = (index + 1) % 10
            faces.append([index, nxt, 10 + nxt, 10 + index])
            faces.append([10 + index, 10 + nxt, 20 + nxt, 20 + index])
            faces.append([20 + index, 20 + nxt, 30])
        faces.append(list(reversed(range(10))))
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.15, 0.72, 0.95], "roughness": 0.12, "metallic": 0.35}
    if any(word in text for word in ("tree", "pine", "fir")):
        vertices = []
        faces = []
        trunk_v, trunk_f = _cylinder(0.16, 1.8, 20)
        _merge(vertices, faces, trunk_v, trunk_f, (0, 0.1, 0))
        canopy_v, canopy_f = _uv_sphere(0.9, 24, 16)
        _merge(vertices, faces, canopy_v, canopy_f, (0, 1.25, 0))
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.13, 0.42, 0.2], "roughness": 0.82, "metallic": 0.0}
    if any(word in text for word in ("sword", "blade", "knife")):
        vertices = [
            [-0.12,-0.15,-0.08],[0.12,-0.15,-0.08],[0.12,-0.15,0.08],[-0.12,-0.15,0.08],
            [-0.08,1.8,-0.04],[0.08,1.8,-0.04],[0.08,1.8,0.04],[-0.08,1.8,0.04],
            [-0.42,-0.2,-0.12],[0.42,-0.2,-0.12],[0.42,-0.2,0.12],[-0.42,-0.2,0.12],
            [-0.1,-0.85,-0.09],[0.1,-0.85,-0.09],[0.1,-0.2,0.09],[-0.1,-0.2,0.09]
        ]
        faces = [[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7],[4,5,6,7],[0,3,2,1],[8,9,10,11],[12,13,14,15],[8,11,15,12],[9,13,14,10]]
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.58, 0.65, 0.72], "roughness": 0.2, "metallic": 0.88}
    if any(word in text for word in ("crate", "box", "chest", "cube")):
        vertices = [[x,y,z] for y in (-1,1) for z in (-1,1) for x in (-1,1)]
        faces = [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]
        return {"vertices": vertices, "faces": faces}, {"base_color": [0.38, 0.22, 0.11], "roughness": 0.62, "metallic": 0.08}
    vertices, faces = _uv_sphere(1.0, 32, 18)
    return {"vertices": vertices, "faces": faces}, {"base_color": [0.48, 0.52, 0.6], "roughness": 0.4, "metallic": 0.15}
