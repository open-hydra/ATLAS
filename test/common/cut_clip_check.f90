!> The triangle clipping of intersection_mod (cellTetPlanes, clipTriangleByTet, polygonMoments, polygonCone,
!> lexPositive) and the 24-tetrahedron centroid of a cell (hexCentroid24), against closed forms: triangles clipped by
!> the 24 tetrahedra of a cube, a face shared by two cells covered once, a cell cut 1e-6 of its size from a face, a
!> one-cell wedge cut by another on the same theta planes, the tie rule of a plane shared by two tetrahedra, a
!> triangle lying on a face between two cells, flat tetrahedra, left-handed cells, a re-entrant cell whose tetrahedra
!> have both signs, the first moment of a covered volume, the centroid and volume of four cells and of a flat one, and
!> a triangle on a face of a cell that only touches tetrahedra of the cell along an edge.
!> Cells are given by their 8 nodes in the chimera order, node 1 + 4 a + b + 2 c for the corner (a, b, c).
program cut_clip_check
  use intersection_mod, only: tet_planes_t, cellTetPlanes, clipTriangleByTet, polygonMoments, polygonCone, &
    lexPositive, hexCentroid24, cross_product, norm
  use, intrinsic :: ieee_arithmetic, only: ieee_is_finite
  implicit none
  integer, parameter :: R8 = kind(1.d0)
  !> The faces of a cell as cycles of its nodes, outward on a right-handed cell: i-, i+, j-, j+, k-, k+
  integer, parameter :: fc(4,6) = reshape([1,3,4,2, 5,6,8,7, 1,5,7,3, 2,4,8,6, 1,2,6,5, 3,7,8,4], [4,6])
  !> cos and sin of 2.5 degrees, as the wedge cells are written
  real(R8), parameter :: CW = 9.9904822158185780E-01_R8, SW = 4.3619387365336000E-02_R8
  integer :: nfail

  nfail = 0

  call cube_triangles()
  call shared_face()
  call thin_layer()
  call wedge_pair()
  call tie_rule()
  call face_triangle_rule()
  call flat_tetrahedra()
  call left_handed_cells()
  call re_entrant_cell()
  call centroid_pins()
  call flat_cell()
  call edge_contact()

  if (nfail > 0) then
    write(*,'(A,I0,A)') 'cut_clip_check: ', nfail, ' check(s) FAILED'
    stop 1
  endif
  write(*,'(A)') 'cut_clip_check: all checks passed'

contains

  !> Triangles in planes z = constant (dyadic nodes) clipped by the 24 tetrahedra of the unit cube: wholly inside,
  !> wholly outside, across one face and across two faces of the cube; area vector, area and first moment of the
  !> clipped part against its closed form (h = 1: the errors are relative to h^2 and h^3)
  subroutine cube_triangles()
    real(R8) :: c(3,8)
    c = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    call triangle_in_cube('wholly inside', c, &
      reshape([0.125_R8, 0.25_R8, 0.375_R8,  0.875_R8, 0.125_R8, 0.375_R8,  0.5_R8, 0.75_R8, 0.375_R8], [3,3]), &
      27._R8/128, [27._R8/256, 81._R8/1024, 81._R8/1024])
    call triangle_in_cube('wholly outside', c, &
      reshape([1.25_R8, 0.25_R8, 0.375_R8,  1.875_R8, 0.5_R8, 0.375_R8,  1.5_R8, 0.875_R8, 0.375_R8], [3,3]), &
      0._R8, [0._R8, 0._R8, 0._R8])
    call triangle_in_cube('across the face x = 1', c, &
      reshape([0.25_R8, 0.25_R8, 0.375_R8,  1.75_R8, 0.25_R8, 0.375_R8,  0.25_R8, 0.75_R8, 0.375_R8], [3,3]), &
      9._R8/32, [21._R8/128, 1._R8/8, 27._R8/256])
    call triangle_in_cube('across the faces x = 1 and y = 1', c, &
      reshape([0.5_R8, 0.5_R8, 0.625_R8,  1.75_R8, 0.5_R8, 0.625_R8,  0.5_R8, 1.75_R8, 0.625_R8], [3,3]), &
      0.25_R8, [3._R8/16, 3._R8/16, 5._R8/32])
  end subroutine cube_triangles

  !> One triangle, oriented +z, clipped by the cube c: expected area a (vector (0, 0, a)) and first moment m
  subroutine triangle_in_cube(what, c, tri, a, m)
    character(len=*), intent(in) :: what
    real(R8), intent(in) :: c(3,8), tri(3,3), a, m(3)
    real(R8) :: S(3), A2, X(3), v, err
    call clip_cell(c, tri, 1.e-12_R8, 0.5_R8*[1._R8, 1._R8, 1._R8], S, A2, X, v)
    err = max(maxval(abs(S - [0._R8, 0._R8, a])), abs(A2 - a), maxval(abs(X - m)))
    call check('cube, triangle '//what//': area vector, area, first moment against the closed form', err, 1.e-15_R8)
  end subroutine triangle_in_cube

  !> The face x = 1 between the cells [0,1]^3 and [1,2] x [0,1]^2: its four triangles, clipped by the 48 tetrahedra
  !> of both cells, are covered once; also with the face moved by 1e-14 h (less than the snap) to either side, and
  !> with both cells rotated (no plane along an axis: the distances of the face to the planes of either cell are
  !> round-off, which the snap sets to zero). Without the tie rule (every plane exclusive, no snap) the face on its
  !> plane is covered by neither cell
  subroutine shared_face()
    real(R8), parameter :: snap = 1.e-12_R8
    real(R8) :: ca(3,8), cb(3,8), ra(3,8), rb(3,8), R(3,3), cov, aface
    real(R8) :: ctr(3)
    ca = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    cb = box_cell([1._R8, 0._R8, 0._R8], [2._R8, 1._R8, 1._R8])
    ctr = [1._R8, 0.5_R8, 0.5_R8]
    R = rotation(0.35_R8, 0.26_R8, 0.17_R8)
    ra = rotated(R, ctr, ca)
    rb = rotated(R, ctr, cb)

    call face_cover(ca, cb, 0._R8, snap, .false., cov, aface)
    call check('shared face on the plane x = 1: covered area, relative to the face', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, 1.e-14_R8, snap, .false., cov, aface)
    call check('shared face moved by +1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, -1.e-14_R8, snap, .false., cov, aface)
    call check('shared face moved by -1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ra, rb, 0._R8, snap, .false., cov, aface)
    call check('shared face of two rotated cells: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ra, rb, 1.e-14_R8, snap, .false., cov, aface)
    call check('shared face of two rotated cells moved by +1e-14 h: covered area, relative', &
      abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ra, rb, -1.e-14_R8, snap, .false., cov, aface)
    call check('shared face of two rotated cells moved by -1e-14 h: covered area, relative', &
      abs(cov - aface)/aface, 1.e-15_R8)

    call face_cover(ca, cb, 0._R8, 0._R8, .true., cov, aface)
    call check('shared face on its plane, every plane exclusive and no snap: covered by neither cell (area)', &
      cov/aface, 1.e-15_R8)
    call face_cover(ra, rb, 0._R8, 0._R8, .false., cov, aface)
    write(*,'(A,ES10.3,A)') 'INFO ', abs(cov - aface)/aface, '  shared face of two rotated cells without snap: '// &
      'covered area minus the face, relative (not checked)'

    ! the same on a face normal to y and on one normal to z (the tie rule of a plane whose normal has no x)
    cb = box_cell([0._R8, 1._R8, 0._R8], [1._R8, 2._R8, 1._R8])
    call face_cover(ca, cb, 0._R8, snap, .false., cov, aface, 4)
    call check('shared face on the plane y = 1: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, 1.e-14_R8, snap, .false., cov, aface, 4)
    call check('shared face y = 1 moved by +1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, -1.e-14_R8, snap, .false., cov, aface, 4)
    call check('shared face y = 1 moved by -1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    cb = box_cell([0._R8, 0._R8, 1._R8], [1._R8, 1._R8, 2._R8])
    call face_cover(ca, cb, 0._R8, snap, .false., cov, aface, 6)
    call check('shared face on the plane z = 1: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, 1.e-14_R8, snap, .false., cov, aface, 6)
    call check('shared face z = 1 moved by +1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
    call face_cover(ca, cb, -1.e-14_R8, snap, .false., cov, aface, 6)
    call check('shared face z = 1 moved by -1e-14 h: covered area, relative', abs(cov - aface)/aface, 1.e-15_R8)
  end subroutine shared_face

  !> The area of the four fan triangles of the face f of cell ca (i+ by default; shared with cell cb, outward of ca),
  !> moved by shift along its normal, that the tetrahedra of ca and cb cover (cov), and the area of the face (aface)
  subroutine face_cover(ca, cb, shift, snap, exclusive, cov, aface, f)
    real(R8), intent(in)  :: ca(3,8), cb(3,8), shift, snap
    logical,  intent(in)  :: exclusive
    real(R8), intent(out) :: cov, aface
    integer,  intent(in), optional :: f
    real(R8) :: t(3,3,4), sf(3), nrm(3), S(3), A, X(3), v
    integer  :: e, k, face
    face = 2
    if (present(f)) face = f
    call fan(ca(:, fc(:,face)), t)
    sf = 0
    do e = 1, 4
      sf = sf + area_vector(t(:,:,e))
    enddo
    nrm = sf/norm(sf)
    cov = 0
    aface = 0
    do e = 1, 4
      aface = aface + norm(area_vector(t(:,:,e)))
      do k = 1, 3
        t(:,k,e) = t(:,k,e) + shift*nrm
      enddo
      call clip_cell(ca, t(:,:,e), snap, node_mean(ca), S, A, X, v, exclusive=exclusive)
      cov = cov + A
      call clip_cell(cb, t(:,:,e), snap, node_mean(cb), S, A, X, v, exclusive=exclusive)
      cov = cov + A
    enddo
  end subroutine face_cover

  !> The unit cube cut by a cell whose face lies 1e-6 inside it, parallel to its face x = 0: open volume 1e-6 of the
  !> cell, axis-aligned and with both cells rotated
  !> The covered part [1e-6, 1] x [0, 1]^2 has the first moment (1 - 1e-6) (0.5 + 5e-7, 0.5, 0.5): the cones' first
  !> moments summed against it, relative to V h
  subroutine thin_layer()
    real(R8) :: g(3,8), h(3,8), R(3,3), ctr(3), vopen, sopen(3,6), spiece(3,6), v, x(3), mcov(3), mex(3)
    integer  :: np
    g = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    h = box_cell([1.e-6_R8, -0.5_R8, -0.5_R8], [2._R8, 1.5_R8, 1.5_R8])
    mex = (1._R8 - 1.e-6_R8)*[0.5_R8 + 5.e-7_R8, 0.5_R8, 0.5_R8]
    call one_cell_cut(g, h, vopen, sopen, spiece, np, .true., mcov)
    call hexCentroid24(g, v, x)
    call check('cell cut 1e-6 h from its face: open volume against 1e-6 V, relative to V', abs(vopen - 1.e-6_R8*v)/v, &
      2.e-13_R8)
    call check('cell cut 1e-6 h from its face: first moment of the covered part, relative to V h', &
      maxval(abs(mcov - mex))/v, 6.e-14_R8)
    ctr = 0.5_R8
    R = rotation(0.349_R8, 0.262_R8, 0.175_R8)
    g = rotated(R, ctr, g)
    h = rotated(R, ctr, h)
    call one_cell_cut(g, h, vopen, sopen, spiece, np, .true., mcov)
    call hexCentroid24(g, v, x)
    call check('rotated cell cut 1e-6 h from its face: open volume against 1e-6 V, relative to V', &
      abs(vopen - 1.e-6_R8*v)/v, 2.e-13_R8)
    mex = (1._R8 - 1.e-6_R8)*ctr + matmul(R, mex - (1._R8 - 1.e-6_R8)*ctr)
    call check('rotated cell cut 1e-6 h from its face: first moment of the covered part, relative to V h', &
      maxval(abs(mcov - mex))/v, 6.e-14_R8)
  end subroutine thin_layer

  !> The wedge cell x [0, 1], r [1, 1.4] cut by the wedge cell x [0.5, 1.5], r [1.2, 1.7], both between the planes
  !> theta = -+2.5 degrees: the covered part is [0.5, 1] x [1.2, 1.4] in (x, r). Closed forms with sin(5 deg) =
  !> 2 S C: V = 0.96 C S, open volume 0.70 C S, open i faces 0.96 C S (x = 0) and 0.44 C S (x = 1) along x, open j
  !> faces 2 S (r = 1) and 1.4 S (r = 1.4) along y, side faces of open area 0.3. The face triangles of H on the theta
  !> planes lie on the faces of G and are no pieces: two pieces (H's faces x = 0.5 and r = 1.2); without the rule
  !> of a triangle lying on a face, one of them is counted twice and the open volume misses
  subroutine wedge_pair()
    real(R8) :: g(3,8), h(3,8), vopen, sopen(3,6), spiece(3,6), v, x(3), hg, cs, err, mcov(3), mex(3)
    integer  :: np
    g = wedge_cell(0._R8, 1._R8, 1._R8, 1.4_R8)
    h = wedge_cell(0.5_R8, 1.5_R8, 1.2_R8, 1.7_R8)
    cs = CW*SW
    call hexCentroid24(g, v, x)
    hg = v**(1._R8/3)
    call check('wedge cell: V24 against 0.96 C S, relative', abs(v - 0.96_R8*cs)/v, 5.e-14_R8)
    call one_cell_cut(g, h, vopen, sopen, spiece, np, .true., mcov)
    call check('wedge pair: open volume against 0.70 C S, relative to V', abs(vopen - 0.70_R8*cs)/v, 5.e-14_R8)
    ! covered part [0.5, 1] x [1.2, 1.4]: volume 0.26 C S, centroid x 0.75, y C (2/3) (1.4^3 - 1.2^3)/(1.4^2 - 1.2^2)
    mex = 0.26_R8*cs*[0.75_R8, CW*(2._R8/3)*(1.4_R8**3 - 1.2_R8**3)/(1.4_R8**2 - 1.2_R8**2), 0._R8]
    call check('wedge pair: first moment of the covered part, relative to V h', maxval(abs(mcov - mex))/(v*hg), &
      6.e-14_R8)
    err = maxval(abs(-sopen(:,1) - [0.96_R8*cs, 0._R8, 0._R8]))/(0.96_R8*cs)
    call check('wedge pair: open face x = 0 along x against 0.96 C S, relative to the face', err, 2.3e-14_R8)
    err = maxval(abs(sopen(:,2) - [0.44_R8*cs, 0._R8, 0._R8]))/(0.96_R8*cs)
    call check('wedge pair: open face x = 1 along x against 0.44 C S, relative to the face', err, 2.3e-14_R8)
    err = maxval(abs(-sopen(:,3) - [0._R8, 2._R8*SW, 0._R8]))/(2._R8*SW)
    call check('wedge pair: open face r = 1 along y against 2 S, relative to the face', err, 2.3e-14_R8)
    err = maxval(abs(sopen(:,4) - [0._R8, 1.4_R8*SW, 0._R8]))/(2.8_R8*SW)
    call check('wedge pair: open face r = 1.4 along y against 1.4 S, relative to the face', err, 2.3e-14_R8)
    err = max(abs(norm(sopen(:,5)) - 0.3_R8), abs(norm(sopen(:,6)) - 0.3_R8))
    call check('wedge pair: open side faces against the open (x, r) area 0.3, absolute', err, 5.6e-15_R8)
    call check('wedge pair: pieces other than two', real(abs(np - 2), R8), 0._R8)
    err = norm(sum(sopen, dim=2) - sum(spiece, dim=2))/hg**2
    call check('wedge pair: open faces minus pieces (closure), relative to h^2', err, 6.4e-15_R8)

    call one_cell_cut(g, h, vopen, sopen, spiece, np, .false.)
    call check_exceeds('wedge pair without the rule of a triangle on a face: open volume misses 0.70 C S, '// &
      'relative to V', abs(vopen - 0.70_R8*cs)/v, 5.e-14_R8)
  end subroutine wedge_pair

  !> Inward normals m and m' of one plane computed by two tetrahedra, opposite up to an error of one ulp in any
  !> component (a component may be the largest in one and not in the other): exactly one of them is inclusive, also
  !> for normals whose x component is zero and whose largest component is y or z.
  !> The largest component alone, without the tolerance, makes both or neither inclusive for some of them
  subroutine tie_rule()
    real(R8) :: a2(3), a3(3), b6(3), o1(3), m1(3), m2(3)
    integer  :: p, q, r, s, t, u, nbad, nnaive, ncase
    a2 = ulps(1._R8/sqrt(2._R8))
    a3 = ulps(1._R8/sqrt(3._R8))
    b6 = ulps(0.6_R8)
    o1 = ulps(1._R8)
    nbad = 0
    nnaive = 0
    ncase = 0
    do p = 1, 3; do q = 1, 3; do r = 1, 3; do s = 1, 3
      m1 = [a2(p), -a2(q), 0._R8]
      m2 = [-a2(r), a2(s), 0._R8]
      ncase = ncase + 1
      if (lexPositive(m1) .eqv. lexPositive(m2)) nbad = nbad + 1
      if (largest_positive(m1) .eqv. largest_positive(m2)) nnaive = nnaive + 1
    enddo; enddo; enddo; enddo
    do p = 1, 3; do q = 1, 3; do r = 1, 3; do s = 1, 3; do t = 1, 3; do u = 1, 3
      m1 = [a3(p), -a3(q), a3(r)]
      m2 = [-a3(s), a3(t), -a3(u)]
      ncase = ncase + 1
      if (lexPositive(m1) .eqv. lexPositive(m2)) nbad = nbad + 1
      if (largest_positive(m1) .eqv. largest_positive(m2)) nnaive = nnaive + 1
    enddo; enddo; enddo; enddo; enddo; enddo
    ! normals without an x component: y and z equal, z the largest, y the largest
    do p = 1, 3; do q = 1, 3; do r = 1, 3; do s = 1, 3
      ncase = ncase + 3
      m1 = [0._R8, a2(p), -a2(q)]
      m2 = [0._R8, -a2(r), a2(s)]
      if (lexPositive(m1) .eqv. lexPositive(m2)) nbad = nbad + 1
      m1 = [0._R8, b6(p), -o1(q)]
      m2 = [0._R8, -b6(r), o1(s)]
      if (lexPositive(m1) .eqv. lexPositive(m2)) nbad = nbad + 1
      m1 = [0._R8, -o1(p), b6(q)]
      m2 = [0._R8, o1(r), -b6(s)]
      if (lexPositive(m1) .eqv. lexPositive(m2)) nbad = nbad + 1
    enddo; enddo; enddo; enddo
    write(*,'(A,I0,A)') 'INFO ', ncase, ' normal pairs (1/sqrt(2), 1/sqrt(3), 0.6 and 1 components, each +-1 ulp)'
    call check('tie rule: pairs m, -m with both or neither inclusive', real(nbad, R8), 0._R8)
    call check_exceeds('largest component without tolerance: pairs with both or neither inclusive', &
      real(nnaive, R8), 0._R8)
  end subroutine tie_rule

  !> The sign of the largest-magnitude component alone (the first on an exact tie)
  logical function largest_positive(m)
    real(R8), intent(in) :: m(3)
    largest_positive = m(maxloc(abs(m), 1)) > 0
  end function largest_positive

  !> x one ulp below, x, one ulp above
  function ulps(x) result(v)
    real(R8), intent(in) :: x
    real(R8) :: v(3)
    v = [nearest(x, -1._R8), x, nearest(x, 1._R8)]
  end function ulps

  !> A triangle lying on the face x = 1 between the cells A = [0,1]^3 and B = [1,2] x [0,1]^2, given the normal nu
  !> of the boundary it belongs to (oriented as nu): it goes wholly to the cell nu points into, B for nu = +x and A
  !> for nu = -x; also with both cells rotated. Without nu the plane's tie rule hands it to B whatever its normal
  subroutine face_triangle_rule()
    real(R8), parameter :: snap = 1.e-12_R8
    real(R8) :: ca(3,8), cb(3,8), R(3,3), ctr(3), p(3,3), pr(3,3), tri(3,3), nu(3), at, aa, ab, err
    real(R8) :: S(3), X(3), v
    integer  :: l, k
    ca = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    cb = box_cell([1._R8, 0._R8, 0._R8], [2._R8, 1._R8, 1._R8])
    p = reshape([1._R8, 0.25_R8, 0.25_R8,  1._R8, 0.75_R8, 0.25_R8,  1._R8, 0.5_R8, 0.75_R8], [3,3])
    at = 0.125_R8
    ctr = [1._R8, 0.5_R8, 0.5_R8]
    R = rotation(0.35_R8, 0.26_R8, 0.17_R8)
    do l = 1, 2
      if (l == 2) then
        ca = rotated(R, ctr, ca)
        cb = rotated(R, ctr, cb)
        pr = rotated(R, ctr, p)
      else
        pr = p
      endif
      do k = 1, 2
        if (k == 1) then
          tri = pr
        else
          tri = pr(:, [1, 3, 2])
        endif
        nu = area_vector(tri)
        nu = nu/norm(nu)
        call clip_cell(ca, tri, snap, node_mean(ca), S, aa, X, v, nu=nu)
        call clip_cell(cb, tri, snap, node_mean(cb), S, ab, X, v, nu=nu)
        if (k == 1) then
          err = max(abs(ab - at), abs(aa))/at
        else
          err = max(abs(aa - at), abs(ab))/at
        endif
        call check('triangle on the face between two cells'//trim(merge(', rotated', '         ', l == 2))// &
          trim(merge(', nu = +x: in B', ', nu = -x: in A', k == 1))//' (area, relative)', err, 4.4e-14_R8)
      enddo
    enddo
    ca = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    tri = p(:, [1, 3, 2])
    call clip_cell(ca, tri, snap, node_mean(ca), S, aa, X, v)
    call check_exceeds('triangle on the face, normal -x, without nu: A does not get it (area missing, relative)', &
      abs(aa - at)/at, 4.4e-14_R8)
  end subroutine face_triangle_rule

  !> The cell on the axis of a wedge (r from 0 to 1): two of its edges have length zero, its face j- is a segment and
  !> its faces i-, i+ are triangles, so six of its tetrahedra are flat (sign 0). They are never clipped and their
  !> planes are not formed (no division by a zero length); the other 18 clip a triangle of the plane x = 1/2 to the
  !> cross section of the cell, the triangle of area C S (the round-off of the crossing points scales with the
  !> clipped triangle, of area 8: the error is relative to it)
  subroutine flat_tetrahedra()
    type(tet_planes_t) :: tp(24)
    real(R8) :: c(3,8), tri(3,3), poly(3,7), S(3), A, X(3), v
    integer  :: n, np, nflat, nbad
    c = wedge_cell(0._R8, 1._R8, 0._R8, 1._R8)
    call cellTetPlanes(c, c(:,1), tp)
    tri = reshape([0.5_R8, -1._R8, -1._R8,  0.5_R8, 3._R8, -1._R8,  0.5_R8, -1._R8, 3._R8], [3,3])
    nflat = 0
    nbad = 0
    do n = 1, 24
      if (.not. all(ieee_is_finite(tp(n)%m))) nbad = nbad + 1
      if (tp(n)%s /= 0._R8) cycle
      nflat = nflat + 1
      call clipTriangleByTet(tri - spread(c(:,1), 2, 3), tp(n), 1.e-12_R8, poly, np)
      if (np /= 0) nbad = nbad + 1
    enddo
    call check('axis cell: flat tetrahedra other than six', real(abs(nflat - 6), R8), 0._R8)
    call check('axis cell: planes not finite, or a flat tetrahedron that clips', real(nbad, R8), 0._R8)
    call clip_cell(c, tri, 1.e-12_R8, node_mean(c), S, A, X, v)
    call check('axis cell: clipped cross section against C S along x, relative to the triangle (area 8)', &
      max(maxval(abs(S - [CW*SW, 0._R8, 0._R8])), abs(A - CW*SW))/8._R8, 1.e-15_R8)
  end subroutine flat_tetrahedra

  !> The cell with a twisted face, as given (right-handed), with its nodes in the mirrored order (the same cell,
  !> left-handed index frame) and its mirror image x -> -x (left-handed, triangles mirrored and reversed so that
  !> they keep their sense): triangles clipped by them give the same area, area vector (mirrored for the mirror
  !> image) and cone volume from the node mean; every tetrahedron has the sign +1
  subroutine left_handed_cells()
    real(R8), parameter :: snap = 1.e-12_R8
    real(R8) :: w(3,8), wl(3,8), wm(3,8), tris(3,3,2), tm(3,3), x0(3), xm(3), M(3)
    real(R8) :: S0(3), A0, X0m(3), v0, S1(3), A1, X1(3), v1, S2(3), A2, X2(3), v2, err1, err2, h
    type(tet_planes_t) :: tp(24)
    integer :: a, b, c, k, nsign
    w = warped_cell()
    h = 1.125_R8**(1._R8/3)
    M = [-1._R8, 1._R8, 1._R8]
    do c = 0, 1; do b = 0, 1; do a = 0, 1
      wl(:, nd(a,b,c)) = w(:, nd(1-a,b,c))
    enddo; enddo; enddo
    do k = 1, 8
      wm(:,k) = M*w(:,k)
    enddo
    nsign = 0
    call cellTetPlanes(w, w(:,1), tp)
    nsign = nsign + count(tp%s /= 1._R8)
    call cellTetPlanes(wl, wl(:,1), tp)
    nsign = nsign + count(tp%s /= 1._R8)
    call cellTetPlanes(wm, wm(:,1), tp)
    nsign = nsign + count(tp%s /= 1._R8)
    call check('twisted cell, mirrored order and mirror image: tetrahedra of sign other than +1', &
      real(nsign, R8), 0._R8)
    tris(:,:,1) = reshape([0.2_R8, 0.3_R8, 0.4_R8,  0.7_R8, 0.2_R8, 0.6_R8,  0.4_R8, 0.8_R8, 0.9_R8], [3,3])
    tris(:,:,2) = reshape([0.5_R8, 0.5_R8, 0.5_R8,  1.6_R8, 0.4_R8, 0.9_R8,  0.3_R8, 1.3_R8, 1.4_R8], [3,3])
    x0 = node_mean(w)
    xm = M*x0
    err1 = 0
    err2 = 0
    do k = 1, 2
      call clip_cell(w, tris(:,:,k), snap, x0, S0, A0, X0m, v0)
      call clip_cell(wl, tris(:,:,k), snap, x0, S1, A1, X1, v1)
      tm(:,1) = M*tris(:,3,k)
      tm(:,2) = M*tris(:,2,k)
      tm(:,3) = M*tris(:,1,k)
      call clip_cell(wm, tm, snap, xm, S2, A2, X2, v2)
      err1 = max(err1, maxval(abs(S1 - S0))/A0, abs(A1 - A0)/A0, abs(v1 - v0)/(A0*h))
      err2 = max(err2, maxval(abs(S2 - M*S0))/A0, abs(A2 - A0)/A0, abs(v2 - v0)/(A0*h))
    enddo
    call check('twisted cell in the mirrored order: area vector, area, cone volume (relative to A, A h)', err1, &
      6.e-14_R8)
    call check('mirror image of the twisted cell: area vector, area, cone volume (relative to A, A h)', err2, 6.e-14_R8)
  end subroutine left_handed_cells

  !> A cell whose (i, j) section is the dart (0, 0), (2, 1), (0, 2), (1, 1) (re-entrant at (1, 1); area 1), z in
  !> [0, 1]: its node mean lies outside the planes of two of its faces, so some of its tetrahedra have the sign -1.
  !> Each part clipped from a triangle counts with the sign of its tetrahedron: the section z = 1/2 has area 1 along
  !> z, the section x = 1/2 is two strips of total area 1/2 along x (y in [0.25, 0.5] and [1.5, 1.75])
  subroutine re_entrant_cell()
    real(R8), parameter :: P(2,4) = reshape([0._R8, 0._R8, 2._R8, 1._R8, 0._R8, 2._R8, 1._R8, 1._R8], [2,4])
    real(R8) :: c(3,8), tri(3,3), S(3), A, X(3), v, vol, xc(3)
    type(tet_planes_t) :: tp(24)
    integer :: ia, ib, ik, q
    do ik = 0, 1; do ib = 0, 1; do ia = 0, 1
      q = merge(merge(3, 2, ib == 1), merge(4, 1, ib == 1), ia == 1)
      c(:, nd(ia,ib,ik)) = [P(1,q), P(2,q), real(ik, R8)]
    enddo; enddo; enddo
    call cellTetPlanes(c, c(:,1), tp)
    call check_exceeds('re-entrant cell: tetrahedra of sign -1', real(count(tp%s < 0._R8), R8), 0._R8)
    call hexCentroid24(c, vol, xc)
    call check('re-entrant cell: V24 against 1', abs(vol - 1._R8), 5.6e-14_R8)
    tri = reshape([-1._R8, -1._R8, 0.5_R8,  5._R8, -1._R8, 0.5_R8,  -1._R8, 5._R8, 0.5_R8], [3,3])
    call clip_cell(c, tri, 1.e-12_R8, node_mean(c), S, A, X, v)
    call check('re-entrant cell: section z = 1/2 against area 1 along z (area vector and area)', &
      max(maxval(abs(S - [0._R8, 0._R8, 1._R8])), abs(A - 1._R8)), 8.9e-14_R8)
    tri = reshape([0.5_R8, -1._R8, -1._R8,  0.5_R8, 5._R8, -1._R8,  0.5_R8, -1._R8, 5._R8], [3,3])
    call clip_cell(c, tri, 1.e-12_R8, node_mean(c), S, A, X, v)
    call check('re-entrant cell: section x = 1/2 against area 1/2 along x (area vector and area)', &
      max(maxval(abs(S - [0.5_R8, 0._R8, 0._R8])), abs(A - 0.5_R8)), 8.9e-14_R8)
  end subroutine re_entrant_cell

  !> A flat cell (all nodes on z = 0): volume 0 and the node mean, finite
  subroutine flat_cell()
    real(R8) :: c(3,8), vol, x(3)
    c = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 0._R8])
    call hexCentroid24(c, vol, x)
    call check('flat cell: volume other than 0', abs(vol), 0._R8)
    if (all(ieee_is_finite(x))) then
      call check('flat cell: centroid other than the node mean', maxval(abs(x - node_mean(c))), 0._R8)
    else
      call check('flat cell: centroid not finite', 1._R8, 0._R8)
    endif
  end subroutine flat_cell

  !> Centroid and volume of the 24 tetrahedra of four cells against their exact values for the nodes as written:
  !> cube, sheared cell, wedge cell, cube with one corner raised (twisted faces); also with the nodes in the mirrored
  !> order (left-handed). The node mean misses the sheared and wedge values, the trilinear centroid the twisted one
  subroutine centroid_pins()
    real(R8) :: c(3,8)
    integer  :: k
    c = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    call pin('cube', c, [0.5_R8, 0.5_R8, 0.5_R8], 1._R8)
    do k = 1, 4
      c(1,k) = 0.5_R8*c(2,k) + 0.25_R8*c(3,k)
    enddo
    call pin('sheared cell', c, [6.6666666666666663E-01_R8, 4.3333333333333335E-01_R8, 4.6666666666666667E-01_R8], &
      0.625_R8)
    call check_exceeds('sheared cell: the node mean misses its centroid, relative to h', &
      maxval(abs(node_mean(c) - [6.6666666666666663E-01_R8, 4.3333333333333335E-01_R8, 4.6666666666666667E-01_R8])) &
      /0.625_R8**(1._R8/3), 2.e-13_R8)
    c = wedge_cell(0._R8, 1._R8, 1._R8, 2._R8)
    call pin('wedge cell', c, [0.5_R8, 1.5540750113495565E+00_R8, 0._R8], 1.3073361412148726E-01_R8)
    call check_exceeds('wedge cell: the node mean misses its centroid, relative to h', &
      maxval(abs(node_mean(c) - [0.5_R8, 1.5540750113495565E+00_R8, 0._R8]))/1.3073361412148726E-01_R8**(1._R8/3), &
      2.e-13_R8)
    c = warped_cell()
    call pin('cell with twisted faces', c, [5.1851851851851849E-01_R8, 5.1851851851851849E-01_R8, &
      5.6828703703703709E-01_R8], 1.125_R8)
    call check_exceeds('cell with twisted faces: the trilinear centroid misses its 24-tetrahedron centroid, '// &
      'relative to h', maxval(abs(trilinear_centroid(c) - [5.1851851851851849E-01_R8, 5.1851851851851849E-01_R8, &
      5.6828703703703709E-01_R8]))/1.125_R8**(1._R8/3), 2.e-13_R8)
  end subroutine centroid_pins

  !> hexCentroid24 of the cell c, and of the same cell with its nodes in the mirrored order, against x and v
  subroutine pin(what, c, x, v)
    character(len=*), intent(in) :: what
    real(R8), intent(in) :: c(3,8), x(3), v
    real(R8) :: cm(3,8), vol, xc(3), h
    integer  :: a, b, k
    h = v**(1._R8/3)
    call hexCentroid24(c, vol, xc)
    call check(what//': 24-tetrahedron centroid, relative to h', maxval(abs(xc - x))/h, 2.e-13_R8)
    call check(what//': 24-tetrahedron volume, relative', abs(vol - v)/v, 5.e-14_R8)
    do k = 0, 1; do b = 0, 1; do a = 0, 1
      cm(:, nd(a,b,k)) = c(:, nd(1-a,b,k))
    enddo; enddo; enddo
    call hexCentroid24(cm, vol, xc)
    call check(what//', nodes in the mirrored order: centroid, relative to h', maxval(abs(xc - x))/h, 2.e-13_R8)
    call check(what//', nodes in the mirrored order: volume, relative', abs(vol - v)/v, 5.e-14_R8)
  end subroutine pin

  !> Centroid of the trilinear cell (the integral of x det J over its volume) by 2-point Gauss quadrature in each
  !> direction, exact: x det J is of degree 3 at most in each variable
  function trilinear_centroid(c) result(xc)
    real(R8), intent(in) :: c(3,8)
    real(R8) :: xc(3), g(2), s(3), x(3), jac(3,3), w, vol, mom(3), dj
    integer  :: l, m, n, a, b, k, d
    g = [0.5_R8 - 0.5_R8/sqrt(3._R8), 0.5_R8 + 0.5_R8/sqrt(3._R8)]
    vol = 0
    mom = 0
    do n = 1, 2; do m = 1, 2; do l = 1, 2
      s = [g(l), g(m), g(n)]
      x = 0
      jac = 0
      do k = 0, 1; do b = 0, 1; do a = 0, 1
        w = lin(a, s(1))*lin(b, s(2))*lin(k, s(3))
        x = x + w*c(:, nd(a,b,k))
        do d = 1, 3
          jac(:,d) = jac(:,d) + c(:, nd(a,b,k))*dlin([a, b, k], s, d)
        enddo
      enddo; enddo; enddo
      dj = dot_product(jac(:,1), cross_product(jac(:,2), jac(:,3)))
      vol = vol + dj
      mom = mom + dj*x
    enddo; enddo; enddo
    xc = mom/vol
  end function trilinear_centroid

  pure real(R8) function lin(a, s)
    integer, intent(in)  :: a
    real(R8), intent(in) :: s
    lin = merge(s, 1._R8 - s, a == 1)
  end function lin

  !> Derivative along d of the shape function of the corner abc at s
  pure real(R8) function dlin(abc, s, d)
    integer, intent(in)  :: abc(3), d
    real(R8), intent(in) :: s(3)
    integer :: e
    dlin = 1
    do e = 1, 3
      if (e == d) then
        dlin = dlin*merge(1._R8, -1._R8, abc(e) == 1)
      else
        dlin = dlin*lin(abc(e), s(e))
      endif
    enddo
  end function dlin

  !> Open volume, open face vectors (outward of G) and piece vectors (out of H, per face of H) of the one-cell block
  !> G cut by the one-cell block H: the face triangles of G clipped by the tetrahedra of H (every face of H is a
  !> block boundary, inclusive), the face triangles of H clipped by the tetrahedra of G with their own normal as nu
  !> (with_nu), the covered volume as cones from the node mean of G. np = faces of H with a piece above 1e-10 h_H^2
  subroutine one_cell_cut(g, h, vopen, sopen, spiece, np, with_nu, mcov)
    real(R8), intent(in)  :: g(3,8), h(3,8)
    real(R8), intent(out) :: vopen, sopen(3,6), spiece(3,6)
    integer,  intent(out) :: np
    logical,  intent(in)  :: with_nu
    real(R8), intent(out), optional :: mcov(3)
    logical,  parameter   :: all_faces(6) = .true.
    real(R8) :: x0(3), vg, vh, xg(3), xh(3), snap, vcov, t(3,3,4), S(3), A, X(3), v, nu(3), m(3), msum(3)
    integer  :: f, e
    x0 = node_mean(g)
    call hexCentroid24(g, vg, xg)
    call hexCentroid24(h, vh, xh)
    snap = 1.e-12_R8*min(vg, vh)**(1._R8/3)
    vcov = 0
    msum = 0
    do f = 1, 6
      call fan(g(:, fc(:,f)), t)
      sopen(:,f) = 0
      do e = 1, 4
        call clip_cell(h, t(:,:,e), snap, x0, S, A, X, v, boundary=all_faces, M=m)
        sopen(:,f) = sopen(:,f) + area_vector(t(:,:,e)) - S
        vcov = vcov + v
        msum = msum + m
      enddo
    enddo
    np = 0
    do f = 1, 6
      call fan(h(:, fc(:,f)), t)
      spiece(:,f) = 0
      do e = 1, 4
        if (with_nu) then
          nu = area_vector(t(:,:,e))
          nu = nu/norm(nu)
          call clip_cell(g, t(:,:,e), snap, x0, S, A, X, v, nu=nu, M=m)
        else
          call clip_cell(g, t(:,:,e), snap, x0, S, A, X, v, M=m)
        endif
        spiece(:,f) = spiece(:,f) + S
        vcov = vcov + v
        msum = msum + m
      enddo
      if (norm(spiece(:,f)) > 1.e-10_R8*vh**(2._R8/3)) np = np + 1
    enddo
    vopen = vg - vcov
    if (present(mcov)) mcov = msum
  end subroutine one_cell_cut

  !> The triangle tri clipped by the 24 tetrahedra of the cell c (local origin: its node 1), each part counted with the
  !> sign of its tetrahedron: area vector S, area A, first moment X, cone volume v from x0 and the cone's first
  !> moment M. nu and boundary as clipTriangleByTet and cellTetPlanes take them; exclusive makes every plane exclusive
  subroutine clip_cell(c, tri, snap, x0, S, A, X, v, nu, boundary, exclusive, M)
    real(R8), intent(in)  :: c(3,8), tri(3,3), snap, x0(3)
    real(R8), intent(out) :: S(3), A, X(3), v
    real(R8), intent(in), optional :: nu(3)
    logical,  intent(in), optional :: boundary(6), exclusive
    real(R8), intent(out), optional :: M(3)
    type(tet_planes_t) :: tp(24)
    real(R8) :: o(3), t(3,3), poly(3,7), sp(3), ap, xp(3), vp, mp(3), msum(3)
    integer  :: n, np, k
    o = c(:,1)
    call cellTetPlanes(c, o, tp, boundary)
    if (present(exclusive)) then
      if (exclusive) then
        do n = 1, 24
          tp(n)%incl = .false.
        enddo
      endif
    endif
    do k = 1, 3
      t(:,k) = tri(:,k) - o
    enddo
    S = 0
    A = 0
    X = 0
    v = 0
    msum = 0
    do n = 1, 24
      call clipTriangleByTet(t, tp(n), snap, poly, np, nu)
      if (np < 3) cycle
      call polygonMoments(poly, np, sp, ap, xp)
      call polygonCone(poly, np, x0 - o, vp, mp)
      S = S + tp(n)%s*sp
      A = A + tp(n)%s*ap
      X = X + tp(n)%s*(xp + ap*o)
      v = v + tp(n)%s*vp
      msum = msum + tp(n)%s*(mp + vp*o)
    enddo
    if (present(M)) M = msum
  end subroutine clip_cell

  !> The four triangles of the face q (a cycle of its nodes) about its node mean, in the sense of the cycle
  subroutine fan(q, t)
    real(R8), intent(in)  :: q(3,4)
    real(R8), intent(out) :: t(3,3,4)
    real(R8) :: m(3)
    integer  :: e
    m = (q(:,1) + q(:,2) + q(:,3) + q(:,4))/4._R8
    do e = 1, 4
      t(:,1,e) = m
      t(:,2,e) = q(:,e)
      t(:,3,e) = q(:,mod(e,4) + 1)
    enddo
  end subroutine fan

  function area_vector(t) result(s)
    real(R8), intent(in) :: t(3,3)
    real(R8) :: s(3)
    s = 0.5_R8*cross_product(t(:,2) - t(:,1), t(:,3) - t(:,1))
  end function area_vector

  function node_mean(c) result(x)
    real(R8), intent(in) :: c(3,8)
    real(R8) :: x(3)
    x = sum(c, dim=2)/8._R8
  end function node_mean

  pure integer function nd(a, b, c)
    integer, intent(in) :: a, b, c
    nd = 1 + 4*a + b + 2*c
  end function nd

  !> The box lo..hi
  function box_cell(lo, hi) result(v)
    real(R8), intent(in) :: lo(3), hi(3)
    real(R8) :: v(3,8)
    integer  :: a, b, c
    do c = 0, 1; do b = 0, 1; do a = 0, 1
      v(:, nd(a,b,c)) = [merge(hi(1), lo(1), a == 1), merge(hi(2), lo(2), b == 1), merge(hi(3), lo(3), c == 1)]
    enddo; enddo; enddo
  end function box_cell

  !> The wedge cell x in [x0, x1], r in [r0, r1] between the planes theta = -+2.5 degrees about the x axis
  function wedge_cell(x0, x1, r0, r1) result(v)
    real(R8), intent(in) :: x0, x1, r0, r1
    real(R8) :: v(3,8), x, r
    integer  :: a, b, c
    do c = 0, 1; do b = 0, 1; do a = 0, 1
      x = merge(x1, x0, a == 1)
      r = merge(r1, r0, b == 1)
      v(:, nd(a,b,c)) = [x, r*CW, real(2*c - 1, R8)*r*SW]
    enddo; enddo; enddo
  end function wedge_cell

  !> The unit cube with its corner (1, 1, 1) raised to (1, 1, 1.5): faces i+, j+, k+ twisted
  function warped_cell() result(v)
    real(R8) :: v(3,8)
    v = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    v(3, nd(1,1,1)) = 1.5_R8
  end function warped_cell

  !> Rotation Rz(az) Ry(ay) Rx(ax)
  function rotation(ax, ay, az) result(R)
    real(R8), intent(in) :: ax, ay, az
    real(R8) :: R(3,3), rx(3,3), ry(3,3), rz(3,3)
    rx = reshape([1._R8, 0._R8, 0._R8,  0._R8, cos(ax), sin(ax),  0._R8, -sin(ax), cos(ax)], [3,3])
    ry = reshape([cos(ay), 0._R8, -sin(ay),  0._R8, 1._R8, 0._R8,  sin(ay), 0._R8, cos(ay)], [3,3])
    rz = reshape([cos(az), sin(az), 0._R8,  -sin(az), cos(az), 0._R8,  0._R8, 0._R8, 1._R8], [3,3])
    R = matmul(rz, matmul(ry, rx))
  end function rotation

  !> The points p rotated by R about c
  function rotated(R, c, p) result(q)
    real(R8), intent(in) :: R(3,3), c(3), p(:,:)
    real(R8) :: q(3, size(p, 2))
    integer  :: k
    do k = 1, size(p, 2)
      q(:,k) = c + matmul(R, p(:,k) - c)
    enddo
  end function rotated

  !> A triangle on the face z = 0 of the unit cube, with the normal of a block boundary pointing out of the cube: the
  !> tetrahedra of the face z = 0 leave it to the cell below, and those of the four side faces touch z = 0 only along
  !> an edge of the cube. No tetrahedron returns a polygon, not even one of zero area along that edge; also with the
  !> triangle moved by +-1e-14 (within snap), where a polygon along the edge would have the width of the round-off
  subroutine edge_contact()
    type(tet_planes_t) :: tp(24)
    real(R8) :: c(3,8), tri(3,3), poly(3,7), S(3), A, X(3), z, amax
    integer :: n, np, nkept, sh
    c = box_cell([0._R8, 0._R8, 0._R8], [1._R8, 1._R8, 1._R8])
    call cellTetPlanes(c, c(:,1), tp)
    nkept = 0
    amax = 0._R8
    do sh = -1, 1
      z = sh*1.e-14_R8
      tri = reshape([-1._R8, -1._R8, z,  3._R8, -1._R8, z,  -1._R8, 3._R8, z], [3,3])
      do n = 1, 24
        call clipTriangleByTet(tri - spread(c(:,1), 2, 3), tp(n), 1.e-12_R8, poly, np, [0._R8, 0._R8, -1._R8])
        if (np == 0) cycle
        nkept = nkept + 1
        if (np >= 3) then
          call polygonMoments(poly, np, S, A, X)
          amax = max(amax, A)
        endif
      enddo
    enddo
    write(*,'(A,I0,A,ES9.2)') '  edge contact: ', nkept, ' polygons returned, largest area ', amax
    call check('triangle on a face given to the other cell: polygons returned by the 24 tetrahedra', &
      real(nkept, R8), 0._R8)
  end subroutine edge_contact

  subroutine check(what, err, tol)
    character(len=*), intent(in) :: what
    real(R8), intent(in) :: err, tol
    if (err <= tol) then
      write(*,'(A,ES10.3,A,ES9.2,A)') 'PASS ', err, ' (tol ', tol, ')  '//what
    else
      write(*,'(A,ES10.3,A,ES9.2,A)') 'FAIL ', err, ' (tol ', tol, ')  '//what
      nfail = nfail + 1
    endif
  end subroutine check

  !> A rule left out must change the result: the error must exceed the tolerance
  subroutine check_exceeds(what, err, tol)
    character(len=*), intent(in) :: what
    real(R8), intent(in) :: err, tol
    if (err > tol) then
      write(*,'(A,ES10.3,A,ES9.2,A)') 'PASS ', err, ' (must exceed ', tol, ')  '//what
    else
      write(*,'(A,ES10.3,A,ES9.2,A)') 'FAIL ', err, ' (must exceed ', tol, ')  '//what
      nfail = nfail + 1
    endif
  end subroutine check_exceeds

end program cut_clip_check
