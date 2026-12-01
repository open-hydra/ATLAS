module intersection_mod
  ! Geometry utilities for the chimera overlap: the volume shared by two hexahedral
  ! cells by tetrahedral clipping, the point-in-hexahedron test, and basic vector ops.
  ! For the cut overlap: triangles clipped by the 24 tetrahedra of a cell, with the
  ! rules of a point lying on a plane, the moments of the clipped polygons, and the
  ! volume and centroid of a cell from the same 24 tetrahedra.
  implicit none
  private
  public :: intersection_type, pointInsideHexahedron, hexOverlapVolume, FaceSelection, &
    TetrahedronVolume, cross_product, norm
  public :: tet_planes_t, cellTetPlanes, clipTriangleByTet, polygonMoments, polygonCone, &
    lexPositive, hexCentroid24

  ! Intersection object: donor/receiver IDs and volume info
  type :: intersection_type
    integer   :: receiverID(4)
    integer   :: donorID(4)
    real(8)   :: inter_volume
    real(8)   :: volume_fraction
    logical   :: nodeinside(8)
  end type intersection_type

  ! One of the 24 tetrahedra of a cell (hexTetrahedra) as four planes, for clipping
  ! triangles: plane p is the face opposite vertex p
  type :: tet_planes_t
    real(8) :: m(3,4) = 0.d0       ! unit normals, oriented toward vertex p (inward)
    real(8) :: q(3,4) = 0.d0       ! a vertex of plane p
    real(8) :: lo(3) = 0.d0, hi(3) = 0.d0   ! bounding box
    real(8) :: s = 0.d0            ! sign in the cell (hexTetrahedra); 0: flat, never clipped
    logical :: incl(4) = .false.   ! a point on plane p (distance 0) is inside
  end type tet_planes_t

  real(8), parameter :: toll1 = 1e-4
  real(8), parameter, public :: fs=10000000

contains

  ! pointInsideHexahedron
  ! Test whether point P is inside a hexahedron defined by vertices.
  subroutine pointInsideHexahedron(P, vertices, inside)
    implicit none
    real(8), dimension(3), intent(in)        :: P
    real(8), dimension(3,8), intent(in)      :: vertices
    logical, intent(out)                     :: inside

    real(8)                   :: volHex, V
    real(8), dimension(3)     :: centroid

    ! Reference volume with the SAME face-pyramid decomposition used for P, evaluated
    ! at the centroid. Another volume of the cell (block%vol, or 5/6 tetrahedra) differs
    ! from it by the volume swept by the non-planar (bilinear) faces: on the cells of a curved mesh
    ! that difference exceeds the tolerance below by orders of magnitude (1e-6..1e-2
    ! relative on an aerospike grid), and every point, the cell centre included,
    ! tested as outside, leaving chimera facelets without donors.
    centroid = sum(vertices, dim=2)/8.d0
    volHex = facePyramidVolume(centroid, vertices)
    V      = facePyramidVolume(P, vertices)

    ! Relative test: the coordinates reach this routine pre-scaled by fs, so an
    ! absolute tolerance on a volume is mesh-size dependent and drops below the
    ! roundoff of V as soon as the cells are not tiny.
    inside = abs(volHex - V) .le. max(toll1, 1.d-8*volHex)

  end subroutine pointInsideHexahedron

  ! facePyramidVolume
  ! Sum of the 12 tetrahedra between P and the two triangles (A,B,C), (A,D,C) of
  ! each face. For every P inside the hexahedron bounded by those triangles it
  ! equals the enclosed volume, whether the faces are planar or not; outside, it
  ! exceeds it.
  function facePyramidVolume(P, vertices) result(V)
    implicit none
    real(8), dimension(3), intent(in)        :: P
    real(8), dimension(3,8), intent(in)      :: vertices
    real(8)                                  :: V

    real(8)                   :: vol1, vol2
    real(8), dimension(3,4)   :: T
    integer                   :: i

    V = 0.d0
    do i = 1, 6
      call FaceSelection(vertices, i, T)
      call TetrahedronVolume(T(:,1), T(:,2), T(:,3), P, vol1)
      call TetrahedronVolume(T(:,1), T(:,4), T(:,3), P, vol2)
      V = V + vol1 + vol2
    end do

  end function facePyramidVolume

  ! hexOverlapVolume
  ! Volume shared by two hexahedra. Each is split into the 24 tetrahedra between
  ! its centroid and the four triangles (face centre, edge) of every face, with
  ! the sign of their orientation: the signed sum is the enclosed volume whatever
  ! the shape of the cell, warped or not convex, and two cells sharing a face
  ! split it the same way, so the cells of a block tile it without gaps or
  ! overlaps. The tetrahedron pairs are intersected exactly (tetOverlapVolume),
  ! which stays accurate on warped cells and on sliver or thin overlaps, where
  ! the face-face intersection of HexahedronIntesectingPoints is ill-conditioned.
  ! vol1 is the volume of hexahedron1 in the same decomposition.
  ! Node order as in the chimera search: 1 + 4*di + dj + 2*dk for the (i,j,k) corner.
  subroutine hexOverlapVolume(hexahedron1, hexahedron2, vol, vol1)
    implicit none
    real(8), dimension(3,8), intent(in) :: hexahedron1, hexahedron2
    real(8), intent(out)                :: vol
    real(8), optional, intent(out)      :: vol1

    real(8) :: t1(3,4,24), t2(3,4,24), s1(24), s2(24), o(3)
    real(8) :: lo1(3,24), hi1(3,24), lo2(3,24), hi2(3,24)
    integer :: a, b

    ! Relative to a node of the cells: the chimera coordinates come scaled by fs
    o = hexahedron1(:,1)
    call hexTetrahedra(hexahedron1, o, t1, s1)
    call hexTetrahedra(hexahedron2, o, t2, s2)
    do a = 1, 24
      lo1(:,a) = minval(t1(:,:,a), dim=2)
      hi1(:,a) = maxval(t1(:,:,a), dim=2)
      lo2(:,a) = minval(t2(:,:,a), dim=2)
      hi2(:,a) = maxval(t2(:,:,a), dim=2)
    end do

    vol = 0.d0
    do b = 1, 24
      if (s2(b) == 0.d0) cycle
      do a = 1, 24
        if (s1(a) == 0.d0) cycle
        if (any(lo1(:,a) > hi2(:,b)) .or. any(lo2(:,b) > hi1(:,a))) cycle
        vol = vol + s1(a)*s2(b)*tetOverlapVolume(t1(:,:,a), t2(:,:,b))
      end do
    end do
    vol = max(vol, 0.d0)

    if (present(vol1)) then
      vol1 = 0.d0
      do a = 1, 24
        vol1 = vol1 + s1(a)*abs(tetSignedVolume(t1(:,:,a)))
      end do
    end if

  end subroutine hexOverlapVolume

  ! hexTetrahedra
  ! The 24 tetrahedra (centroid, face centre, edge) of a hexahedron, translated by -o,
  ! and the sign of their volume relative to the whole cell (+1 everywhere on a
  ! regular cell, whether its (i,j,k) frame is right- or left-handed).
  subroutine hexTetrahedra(vertices, o, t, s)
    implicit none
    real(8), dimension(3,8), intent(in)   :: vertices
    real(8), dimension(3), intent(in)     :: o
    real(8), dimension(3,4,24), intent(out) :: t
    real(8), dimension(24), intent(out)   :: s

    ! The six faces as outward cycles (i-, i+, j-, j+, k-, k+)
    integer, parameter :: face(4,6) = reshape([1,3,4,2, 5,6,8,7, 1,5,7,3, &
                                               2,4,8,6, 1,2,6,5, 3,7,8,4], [4,6])
    real(8) :: v(3,8), c(3), f(3), sv, vol
    integer :: i, e, n

    do i = 1, 8
      v(:,i) = vertices(:,i) - o
    end do
    c = sum(v, dim=2)/8.d0
    n = 0
    vol = 0.d0
    do i = 1, 6
      f = (v(:,face(1,i)) + v(:,face(2,i)) + v(:,face(3,i)) + v(:,face(4,i)))/4.d0
      do e = 1, 4
        n = n + 1
        t(:,1,n) = c
        t(:,2,n) = f
        t(:,3,n) = v(:,face(e,i))
        t(:,4,n) = v(:,face(mod(e,4)+1,i))
        sv = tetSignedVolume(t(:,:,n))
        s(n) = sign(1.d0, sv)
        if (sv == 0.d0) s(n) = 0.d0
        vol = vol + sv
      end do
    end do
    if (vol < 0.d0) s = -s

  end subroutine hexTetrahedra

  ! tetOverlapVolume
  ! Volume of the intersection of two tetrahedra: A clipped by the four half-spaces
  ! of B, the clipped pieces kept as tetrahedra (a plane leaves at most three of one).
  function tetOverlapVolume(A, B) result(vol)
    implicit none
    real(8), dimension(3,4), intent(in) :: A, B
    real(8)                             :: vol

    integer, parameter :: MAXT = 81           ! 3**4 pieces after the four planes
    integer, parameter :: opp(3,4) = reshape([2,3,4, 1,3,4, 1,2,4, 1,2,3], [3,4])
    real(8) :: cur(3,4,MAXT), nxt(3,4,MAXT), nrm(3), q(3), d(4), side
    integer :: ncur, nnxt, f, p, i

    vol = 0.d0
    ncur = 1
    cur(:,:,1) = A
    do f = 1, 4
      ! Plane of the face of B opposite to vertex f, normal towards that vertex
      q    = B(:,opp(1,f))
      nrm  = cross_product(B(:,opp(2,f)) - q, B(:,opp(3,f)) - q)
      side = dot_product(nrm, B(:,f) - q)
      if (side == 0.d0) return                ! B is flat
      if (side < 0.d0) nrm = -nrm
      nnxt = 0
      do p = 1, ncur
        do i = 1, 4
          d(i) = dot_product(nrm, cur(:,i,p) - q)
        end do
        call clipTetrahedron(cur(:,:,p), d, nxt, nnxt)
      end do
      if (nnxt == 0) return
      ncur = nnxt
      cur(:,:,1:ncur) = nxt(:,:,1:ncur)
    end do

    do p = 1, ncur
      vol = vol + abs(tetSignedVolume(cur(:,:,p)))
    end do

  end function tetOverlapVolume

  ! clipTetrahedron
  ! Append to out the part of tetrahedron T where the plane distance d > 0, as
  ! one tetrahedron (one vertex inside) or the three of a prism (two or three inside).
  subroutine clipTetrahedron(T, d, out, nout)
    implicit none
    real(8), dimension(3,4), intent(in)    :: T
    real(8), dimension(4), intent(in)      :: d
    real(8), dimension(:,:,:), intent(inout) :: out
    integer, intent(inout)                 :: nout

    integer :: ins(4), outs(4), nin, nou, i
    real(8) :: p1(3), p2(3), p3(3), x1(3), x2(3), x3(3)

    if (all(d >= 0.d0)) then
      call put(T(:,1), T(:,2), T(:,3), T(:,4))
      return
    end if
    nin = 0; nou = 0
    do i = 1, 4
      if (d(i) > 0.d0) then
        nin = nin + 1; ins(nin) = i
      else
        nou = nou + 1; outs(nou) = i
      end if
    end do

    select case (nin)
    case (1)
      x1 = T(:,ins(1))
      call put(x1, cut(ins(1),outs(1)), cut(ins(1),outs(2)), cut(ins(1),outs(3)))
    case (2)
      ! Prism between the triangles (x1, p1, p2) and (x2, p3, p4), cut on the edges from x1 and x2
      x1 = T(:,ins(1)); x2 = T(:,ins(2))
      p1 = cut(ins(1),outs(1)); p2 = cut(ins(1),outs(2)); p3 = cut(ins(2),outs(1))
      call put(x1, p1, p2, x2)
      call put(p1, p2, x2, p3)
      call put(p2, x2, p3, cut(ins(2),outs(2)))
    case (3)
      ! Prism between the triangle (x1, x2, x3) and its cut along the edges to the outside vertex
      x1 = T(:,ins(1)); x2 = T(:,ins(2)); x3 = T(:,ins(3))
      p1 = cut(ins(1),outs(1)); p2 = cut(ins(2),outs(1)); p3 = cut(ins(3),outs(1))
      call put(x1, x2, x3, p1)
      call put(x2, x3, p1, p2)
      call put(x3, p1, p2, p3)
    end select

  contains

    ! Point of edge i-j on the plane (d(i) > 0 >= d(j))
    function cut(i, j) result(x)
      integer, intent(in) :: i, j
      real(8)             :: x(3)
      x = T(:,i) + (d(i)/(d(i) - d(j)))*(T(:,j) - T(:,i))
    end function cut

    subroutine put(a, b, c, e)
      real(8), intent(in) :: a(3), b(3), c(3), e(3)
      nout = nout + 1
      out(:,1,nout) = a
      out(:,2,nout) = b
      out(:,3,nout) = c
      out(:,4,nout) = e
    end subroutine put

  end subroutine clipTetrahedron

  ! tetSignedVolume
  function tetSignedVolume(T) result(vol)
    implicit none
    real(8), dimension(3,4), intent(in) :: T
    real(8)                             :: vol
    vol = dot_product(T(:,2) - T(:,1), cross_product(T(:,3) - T(:,1), T(:,4) - T(:,1)))/6.d0
  end function tetSignedVolume

  ! cellTetPlanes
  ! The 24 tetrahedra of a cell (hexTetrahedra, nodes in the chimera order, translated
  ! by -o) as planes for clipTriangleByTet. A plane shared by two tetrahedra has
  ! opposite inward normals in them: a point on it is inside the one whose normal is
  ! positive by lexPositive and outside the other, so it belongs to exactly one. With
  ! boundary(f) the base plane of the four tetrahedra of face f (i-, i+, j-, j+, k-,
  ! k+) is inclusive: a point on that face, a boundary of the block, is inside.
  ! A flat tetrahedron (sign 0, or a face of zero area) keeps sign 0 and no planes.
  subroutine cellTetPlanes(vertices, o, tp, boundary)
    implicit none
    real(8), dimension(3,8), intent(in)       :: vertices
    real(8), dimension(3), intent(in)         :: o
    type(tet_planes_t), dimension(24), intent(out) :: tp
    logical, dimension(6), intent(in), optional :: boundary

    integer, parameter :: opp(3,4) = reshape([2,3,4, 1,3,4, 1,2,4, 1,2,3], [3,4])
    real(8) :: t(3,4,24), s(24), nrm(3), side, nn
    integer :: n, p

    call hexTetrahedra(vertices, o, t, s)
    do n = 1, 24
      tp(n)%lo = minval(t(:,:,n), dim=2)
      tp(n)%hi = maxval(t(:,:,n), dim=2)
      tp(n)%s  = s(n)
      if (s(n) == 0.d0) cycle
      do p = 1, 4
        nrm  = cross_product(t(:,opp(2,p),n) - t(:,opp(1,p),n), t(:,opp(3,p),n) - t(:,opp(1,p),n))
        side = dot_product(nrm, t(:,p,n) - t(:,opp(1,p),n))
        nn   = norm(nrm)
        if (side == 0.d0 .or. nn == 0.d0) then
          tp(n)%s = 0.d0
          exit
        end if
        if (side < 0.d0) nrm = -nrm
        tp(n)%m(:,p)  = nrm/nn
        tp(n)%q(:,p)  = t(:,opp(1,p),n)
        tp(n)%incl(p) = lexPositive(tp(n)%m(:,p))
      end do
      if (tp(n)%s == 0.d0) then
        tp(n)%m = 0.d0
        tp(n)%q = 0.d0
        tp(n)%incl = .false.
        cycle
      end if
      if (present(boundary)) then
        if (boundary((n - 1)/4 + 1)) tp(n)%incl(1) = .true.
      end if
    end do

  end subroutine cellTetPlanes

  ! lexPositive
  ! Tie rule of a plane shared by two tetrahedra, whose inward unit normals are
  ! opposite up to round-off: true for exactly one of m and -m, the one whose
  ! largest-magnitude component is positive. Components within 1e-9 of the largest
  ! count as equal and the first of them decides, so that two normals computed with
  ! different round-off fall on the two sides.
  logical function lexPositive(m)
    implicit none
    real(8), dimension(3), intent(in) :: m

    real(8) :: mx
    integer :: k

    lexPositive = .false.
    mx = maxval(abs(m))
    do k = 1, 3
      if (abs(m(k)) >= mx - 1.d-9*mx) then
        lexPositive = m(k) > 0.d0
        return
      end if
    end do

  end function lexPositive

  ! clipTriangleByTet
  ! The part of triangle tri inside tetrahedron tp (coordinates of cellTetPlanes), as
  ! the convex polygon poly(:,1:np) in the sense of tri; np = 0 when there is none.
  ! Sutherland-Hodgman over the four planes, with d the distance to the plane: a vertex
  ! with |d| < snap lies on it (d = 0), and a vertex on a plane is inside when the
  ! plane is inclusive; a polygon with no vertex beyond a plane on its inner side and
  ! one beyond it on the outer side leaves only a segment or a point: nothing. nu, the unit normal of a triangle of the boundary of the other
  ! block (out of it), decides a plane parallel to the triangle (|m . nu| > 1 - 1e-9):
  ! inclusive when m . nu > 0, so that a triangle lying on a face between two cells
  ! goes to the cell nu points into. A tetrahedron whose box lies farther than snap
  ! from the triangle's box gives nothing at once.
  subroutine clipTriangleByTet(tri, tp, snap, poly, np, nu)
    implicit none
    real(8), dimension(3,3), intent(in)  :: tri
    type(tet_planes_t), intent(in)       :: tp
    real(8), intent(in)                  :: snap
    real(8), dimension(3,7), intent(out) :: poly
    integer, intent(out)                 :: np
    real(8), dimension(3), intent(in), optional :: nu

    ! A convex polygon gains at most one vertex per plane (3 + 4); round-off cannot
    ! make more than 13 from four passes
    integer, parameter :: MAXV = 16
    real(8) :: cur(3,MAXV), nxt(3,MAXV), d(MAXV), dn
    logical :: ins(MAXV), inc
    integer :: nc, nn, p, i, j

    np = 0
    poly = 0.d0
    if (tp%s == 0.d0) return
    if (any(minval(tri, dim=2) > tp%hi + snap) .or. any(tp%lo > maxval(tri, dim=2) + snap)) return

    nc = 3
    cur(:,1:3) = tri
    do p = 1, 4
      inc = tp%incl(p)
      if (present(nu)) then
        dn = dot_product(tp%m(:,p), nu)
        if (abs(dn) > 1.d0 - 1.d-9) inc = dn > 0.d0
      end if
      do i = 1, nc
        d(i) = dot_product(tp%m(:,p), cur(:,i) - tp%q(:,p))
        if (abs(d(i)) < snap) d(i) = 0.d0
        ins(i) = d(i) > 0.d0 .or. (d(i) == 0.d0 .and. inc)
      end do
      if (.not. any(ins(1:nc))) return
      if (.not. any(d(1:nc) > 0.d0) .and. any(d(1:nc) < 0.d0)) return
      if (all(ins(1:nc))) cycle
      nn = 0
      do i = 1, nc
        j = mod(i, nc) + 1
        if (ins(i)) then
          nn = nn + 1
          nxt(:,nn) = cur(:,i)
          if (.not. ins(j)) then
            nn = nn + 1
            nxt(:,nn) = cut(i, j)
          end if
        else if (ins(j)) then
          nn = nn + 1
          nxt(:,nn) = cut(j, i)
        end if
      end do
      nc = nn
      cur(:,1:nc) = nxt(:,1:nc)
    end do

    if (nc > 7) then
      write(*,'(A,I0,A)') '[ERROR] clipTriangleByTet: a clipped triangle has ', nc, ' vertices (internal)'
      stop 1
    end if
    np = nc
    poly(:,1:np) = cur(:,1:np)

  contains

    ! Point of edge i-j on the plane, i inside and j outside (d(i) > d(j))
    function cut(i, j) result(x)
      integer, intent(in) :: i, j
      real(8)             :: x(3)
      x = cur(:,i) + (d(i)/(d(i) - d(j)))*(cur(:,j) - cur(:,i))
    end function cut

  end subroutine clipTriangleByTet

  ! polygonMoments
  ! Area vector S, area A and first moment X (area times centroid) of the polygon
  ! poly(:,1:np), as the fan of triangles from its first vertex.
  subroutine polygonMoments(poly, np, S, A, X)
    implicit none
    real(8), dimension(:,:), intent(in) :: poly
    integer, intent(in)                 :: np
    real(8), dimension(3), intent(out)  :: S, X
    real(8), intent(out)                :: A

    real(8) :: st(3), at
    integer :: k

    S = 0.d0
    A = 0.d0
    X = 0.d0
    do k = 2, np - 1
      st = 0.5d0*cross_product(poly(:,k) - poly(:,1), poly(:,k+1) - poly(:,1))
      at = norm(st)
      S = S + st
      A = A + at
      X = X + at*(poly(:,1) + poly(:,k) + poly(:,k+1))/3.d0
    end do

  end subroutine polygonMoments

  ! polygonCone
  ! Signed volume v and first moment m1 of the cone from x0 over the polygon
  ! poly(:,1:np) (v > 0 when the polygon faces away from x0): summed over a closed
  ! oriented surface, the enclosed volume and its first moment.
  subroutine polygonCone(poly, np, x0, v, m1)
    implicit none
    real(8), dimension(:,:), intent(in) :: poly
    integer, intent(in)                 :: np
    real(8), dimension(3), intent(in)   :: x0
    real(8), intent(out)                :: v
    real(8), dimension(3), intent(out)  :: m1

    real(8) :: vt
    integer :: k

    v  = 0.d0
    m1 = 0.d0
    do k = 2, np - 1
      vt = dot_product(poly(:,1) - x0, cross_product(poly(:,k) - x0, poly(:,k+1) - x0))/6.d0
      v  = v + vt
      m1 = m1 + vt*(x0 + poly(:,1) + poly(:,k) + poly(:,k+1))/4.d0
    end do

  end subroutine polygonCone

  ! hexCentroid24
  ! Volume and centroid of a cell (nodes in the chimera order) as the polyhedron
  ! bounded by the fans of its faces about their node means: the 24 tetrahedra of
  ! hexTetrahedra weighted by their signed volumes, the same for either node order
  ! (right- or left-handed). The volume equals the trilinear volume of compute_volume
  ! (grid_mod) in exact arithmetic; the centroid is not the trilinear one on a cell with
  ! twisted faces. A cell of zero volume gets vol = 0 and its node mean. svol: the signed
  ! sum of the 24 volumes, of the sign of the cell's (i,j,k) frame (negative on an
  ! inverted cell of a right-handed block).
  subroutine hexCentroid24(vertices, vol, x, svol)
    implicit none
    real(8), dimension(3,8), intent(in) :: vertices
    real(8), intent(out)                :: vol
    real(8), dimension(3), intent(out)  :: x
    real(8), intent(out), optional      :: svol

    real(8) :: t(3,4,24), s(24), sv, sumv, m(3)
    integer :: n

    call hexTetrahedra(vertices, vertices(:,1), t, s)
    sumv = 0.d0
    m    = 0.d0
    do n = 1, 24
      sv   = tetSignedVolume(t(:,:,n))
      sumv = sumv + sv
      m    = m + sv*(t(:,1,n) + t(:,2,n) + t(:,3,n) + t(:,4,n))/4.d0
    end do
    if (present(svol)) svol = sumv
    if (sumv == 0.d0) then
      vol = 0.d0
      x   = sum(vertices, dim=2)/8.d0
      return
    end if
    vol = abs(sumv)
    x   = vertices(:,1) + m/sumv

  end subroutine hexCentroid24

  ! FaceSelection
  ! Return the 4 vertices of face `id` from 3x8 `vertices` in 3x4 `face`.
  subroutine FaceSelection(vertices, id, face)
    implicit none
    real(8), dimension(3,8), intent(in)  :: vertices
    integer, intent(in)                  :: id
    real(8), dimension(3,4), intent(out) :: face

    integer               :: i
    real(8), dimension(3) :: A, B, C, D
    integer, parameter    :: index_map(24) = (/ 1,2,4,3, &
      1,3,7,5, &
      1,2,6,5, &
      2,4,8,6, &
      3,4,8,7, &
      5,6,8,7 /)

    i = id*4 - 3
    A = vertices(:, index_map(i))
    B = vertices(:, index_map(i+1))
    C = vertices(:, index_map(i+2))
    D = vertices(:, index_map(i+3))
    face = reshape((/ A, B, C, D /), (/ 3, 4 /))

  end subroutine FaceSelection

  ! TetrahedronVolume
  subroutine TetrahedronVolume(A, B, C, D, vol)
    implicit none
    real(8), dimension(3), intent(in)  :: A, B, C, D
    real(8), intent(out)               :: vol

    real(8), dimension(3) :: AB, AC, AD

    AB = B - A
    AC = C - A
    AD = D - A
    vol = abs(dot_product(AB, cross_product(AC, AD))) / 6.0

  end subroutine TetrahedronVolume

  ! cross_product
  function cross_product(x, y) result(xprod)
    implicit none
    real(8), dimension(3) :: x, y
    real(8), dimension(3) :: xprod
    xprod(1) = x(2)*y(3) - x(3)*y(2)
    xprod(2) = x(3)*y(1) - x(1)*y(3)
    xprod(3) = x(1)*y(2) - x(2)*y(1)
  end function cross_product

  ! norm
  function norm(x) result(normx)
    implicit none
    real(8), dimension(3) :: x
    real(8)               :: normx
    normx = sqrt(x(1)**2 + x(2)**2 + x(3)**2)
  end function norm

end module intersection_mod
